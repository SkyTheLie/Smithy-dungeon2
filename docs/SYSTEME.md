# Systeme

Jedes System: Zweck, Dateien, wie es funktioniert. Neue Systeme hier anhängen.

## Ablauf (Game, RunScene)

- **Dateien:** `scripts/core/game.gd` (Autoload `Game`), `scenes/run/run.tscn` + `run.gd`
- Ablauf: Hauptmenü → „Neues Spiel“ (`Game.start_intro`) → Intro → Laden (`Game.to_shop`) → Dungeon-Brett „Betreten“ → Charakter → `Game.start_new_run(id)`: neuer `RunState` mit zufälligem Seed, lädt `run.tscn`. Run-Ende „Zum Laden“ → Laden (nächster Tag). „Weiter“ im Hauptmenü → Laden.
- `RunScene` baut die Ebene (`Dungeon.build`), verbindet HUD, Pause (Esc, auch beim Verlassen des Fensters), Tab (Inventar), M (Karte) und gibt die Mausbewegung an den Spieler.
- Falltür → `Game.next_floor()` (gleicher Run, nächste Ebene) oder nach der letzten Ebene der Sieg-Bildschirm. Tod → End-Bildschirm.
- Szenenbaum: `Run` (Node) › `View` (SubViewportContainer, stretch) › `Viewport` (SubViewport 640×360) › `World` (Node3D: `Environment`, `Dungeon`, `Player`); daneben `HUD`, `PauseMenu`, `EndScreen` (CanvasLayer).

## Run-Zustand (RunState, ShotStats)

- **Dateien:** `scripts/systems/run_state.gd`, `scripts/systems/shot_stats.gd`, Daten `data/player.json`, `data/items.json`, `data/synergies.json`
- `give` (Münzen/Bomben/Schlüssel beim Aufheben), `per_coin` (Goldglut: Werte steigen mit den Münzen, `compute_stats` läuft bei jeder Münz-Änderung neu), `blast_proof` (eigene Bomben schaden nicht, `Dungeon.explode`), `mantle` (`block_with_mantle`, jeder neue Raum lädt ihn neu).
- Leben in **halben Herzen** (`health`), `max_hearts`, Münzen, Bomben, Schlüssel, Items, Ebene, Kills.
- `add_item` → `compute_stats`: Startwerte + alle Items + aktive Synergien. Zahlen addieren, `*_mult` multiplizieren, `spread` nimmt den größten Wert. Modus: `beam` schlägt `bomb` schlägt `fire`.
- Synergie: aus jeder `requires`-Gruppe ein Item vorhanden. Neue Synergien sendet `synergy_found` (HUD zeigt „Synergie: …!“).
- `pick_item(pool)`: nie zweimal dasselbe Item pro Run.

## Ebene (FloorLayout, Dungeon, RoomBuilder)

- **Dateien:** `scripts/systems/floor_layout.gd`, `scenes/run/dungeon.gd`, `dungeon_room.gd`, `room_builder.gd`, Daten `data/floors.json`
- **Aufgeteilt (2026-11-30):** `dungeon.gd` hält zwei Helfer: `dungeon.traps` (`scenes/run/dungeon_traps.gd`, `DungeonTraps`: Pfeil-Wände, Monster-Falle, Feuer-Räume, Stachelsteine) und `dungeon.chests` (`scenes/run/dungeon_chests.gd`, `DungeonChests`: Kisten, Stein-Kammer, Öffnen mit F). Seit `aufraeumen/dungeon-2` auch: Boden-Fallen (`hazards`, `add_hazard`, `place_player_trap`, `shot_ended`, `check_hazards`) in `DungeonTraps`; Geheimraum, Opferstein, Glutpakt/Schrein in `dungeon.extra_rooms` (`scenes/run/dungeon_extra_rooms.gd`, `DungeonExtraRooms`); Testraum-Aufbau in `dungeon.test_room` (`scenes/run/dungeon_test_room.gd`, `DungeonTestRoom`; Betreten/Verlassen bleibt `Dungeon.toggle_test_room`). Beide ziehen ihren Zufall aus `Dungeon.random()`, damit ein Seed dieselbe Ebene gibt. Öffentliche Dungeon-Helfer für sie: `drop_loot`, `drop_pickup`, `place_rock`, `place_hazards`, `add_item_pedestal`, `start_fight`.
- `FloorLayout.generate`: Raster 9×8, Start in der Mitte, Räume wachsen nach außen (jeder neue Raum berührt nur einen), danach werden drei Sackgassen zu Boss (am weitesten weg, mind. 3 Räume), Item-Raum und Shop.
- Räume liegen in 3D nebeneinander (15 × 11 m, Wände 3 m); Türöffnungen, wo Nachbarn sind. Farbiger Rahmen: Boss rot, Item gold, Shop grün.
- Raum betreten (ganz drin, nicht im Türdurchgang): normale Räume schließen ihre Türen (`Door.set_closed`) und lassen die vorher ausgewürfelten Gegner erscheinen; der letzte Gegner öffnet sie wieder, manchmal fällt eine Belohnung (`room_drops`).
- Schlüssel-Türen (`key_doors`): Anfassen mit Schlüssel öffnet sie für immer.
- Boss-Raum: Boss erscheint, Lebensbalken oben; danach Falltür (letzte Ebene: goldenes Licht), Boss-Item, ein Herz.
- `explode`: Schaden im Umkreis, sprengt Steine (manchmal mit Münze), eigene Bomben treffen auch den Spieler.

## Testraum (nur beim Start aus dem Editor)

- **Dateien:** `scenes/run/dungeon.gd` (Abschnitt „Test room“), `scenes/objects/pedestal.gd` (`refill`, `RESET`), `RunState.clear_items`
- Admin-Menü (P, nur `OS.is_debug_build()`) → Knopf „Testraum“ bringt den Spieler in einen geschlossenen Raum weit weg von der Ebene (Zelle -10/-10). Nicht während eines Kampfes. Derselbe Knopf = zurück an die alte Stelle.
- Darin ein Sockel für jedes Item aus `data/items.json` (kostenlos). Der rote Sockel „Alle Items ablegen“ nimmt alle Items weg (Herzen zurück auf den Startwert) und füllt alle Sockel wieder. Münzen, Bomben und Schlüssel bleiben.
- Der Raum wird erst beim ersten P gebaut. Keine Gegner darin.

## Spieler und Waffe (Player, Weapon, Projectile)

- **Dateien:** `scenes/actors/player.tscn/.gd`, `weapon.gd`, `projectile.gd`
- Pause nur noch mit Esc (P = Testraum). WASD relativ zur Blickrichtung, Maus dreht (Empfindlichkeit in den Einstellungen), E legt eine Bombe (1,6 s Zündschnur; seit 2026-12-03 nicht mehr Rechtsklick, außer man legt Bombe in den Einstellungen auf Rechtsklick: `Controls.set_mouse`, Maustasten `MOUSE_BINDABLE`, gespeichert negativ in `settings.cfg`). Nach einem Treffer 1 s unverwundbar.
- Dünner weißer Ring am Boden unter dem Spieler zeigt die Körpergröße (`hit_radius`, wächst/schrumpft mit Items; `Fx.ring`).
- Linksklick halten = Dauerfeuer. Schüsse zielen genau auf den Punkt unter dem Fadenkreuz.
- **Feuerball:** fliegt `reach` Meter, fällt dann zu Boden. Flags: `homing` (lenkt zum nächsten Gegner), `pierce`, `bounce` (2×), `boomerang`, `split` (4 Funken beim Treffer), `wave`, `bread` (Brot: Gegner rennen 2,5 s weg), `jitter` (Schrot streut), `explosive`, `burn`/`slow` (Gegner brennen / werden langsamer: `Enemy.afflict`, auch beim Strahl), `grow` (Schaden steigt mit der Flugweite), `shield` (zerstört Gegner-Schüsse). Werte in `player.json` `effects`.
- **Bomben-Modus:** Wurf im Bogen, explodiert am Boden/Gegner; mit `split` Streubomben, mit `homing` rollen sie zum Gegner.
- **Strahl-Modus:** gedrückt halten = Feuerstrahl (Schaden alle 0,1 s); mehrere Schüsse = mehrere Strahlen; `homing` biegt ihn zum Gegner; `explosive` lässt am Ende explodieren.
- **Aufladen (`charge`):** halten lädt (Balken unten), loslassen schießt bis 3× Schaden und größer; mit Strahl: Feuerstoß, so lang wie aufgeladen (Drachenatem).
- **Glutmond (`orbitals`):** Feuerbälle kreisen um den Spieler, verbrennen Gegner, zerstören Gegner-Schüsse.

## Gegner (Enemy, EnemyShot)

- **Aufgeteilt (2026-11-30):** Zustände aus Spieler-Treffern (Brennen, Gift, Verlangsamen, Bluten, Einfrieren, Taumeln) in `scenes/actors/enemy_status.gd` (`EnemyStatus`, `Enemy.status`; Furcht bleibt `Enemy._confused`); Wurf-Angriffe der Bosse (Säure, Wandwürmer, Meteor) in `scenes/actors/boss_throws.gd` (`BossThrows`, von `BossBrain` aufgerufen). Lager-Komfort (Sets, Rückkauf, Sperren, Sortieren) in `scripts/systems/stash_comfort.gd` (`StashComfort`), Behälter in `scripts/systems/stash_containers.gd` (`StashContainers`), Tauschen in `Trades` (`trade`, `can_trade`, `home_count`); Spielstand-Zugriff für diese Helfer: `MetaState.read_value` / `write_value` / `save_game`.

- **Dateien:** `scenes/actors/enemy.gd`, `enemy_shot.gd`, Daten `data/enemies.json`
- Smithy-Kampfbilder (`<sprite>_walk.png`, `_death.png`, 6 Bilder à 48 px) als Billboard, gespiegelt je nach Laufrichtung, rot beim Treffer. Dünner orangener Ring am Boden = Treffer-Radius (`radius`); unter der Erde / unsichtbar ausgeblendet.
- KI: `lurk` (Ratten: stehen `wake` Sekunden, laufen dann langsam los), `chase`, `fly`, `hop`, `shooter` (hält Abstand, schießt), `boss` (Angriffe `dash`, `summon`, `ring`, `spray` reihum, unter halbem Leben schneller).
- Berührung kostet `damage` halbe Herzen.

## Oberfläche (Hud, Minimap, Menüs)

- **Dateien:** `scenes/ui/hud/` (`hud.tscn`, `minimap.gd`, `heart_bar.gd`, `crosshair.gd`), `scenes/ui/menus/` (Einstellungen, Pause, Ende), `scenes/ui/main_menu/` (aus Smithy)
- Minimap oben rechts: aktueller Raum von oben, Türen (grau offen, braun zu, gold verschlossen), Steine, liegende Dinge als ihr eigenes Bild (Herz, Bombe, Schlüssel, Beute, Item auf dem Sockel; `Pickup.map_icon`/`Pedestal.map_icon`), Gegner (rot), Spieler (grün mit Blickrichtung). **M** zoomt auf die Ebene. Nebel: nur besuchte Räume und ihre direkten Nachbarn sind zu sehen (`Dungeon.known_cells`), der Boss-Raum erscheint wie jeder Raum erst als Nachbar eines besuchten Raums und bekommt dann einen roten Rand. Geheimräume erscheinen erst nach dem Betreten. Auf der großen Karte zeigt jeder besuchte Raum unten eine Reihe Bilder von dem, was dort noch liegt (zu viele: „+“).
- **Werte-Liste** links unter den Zählern (`scenes/ui/hud/stat_list.gd`, `StatList`): Schaden, Angriffstempo, Tempo, Reichweite, Glück. Steht man näher als 2,6 m an einem Podest mit Item (`Dungeon.near_item_pedestal`, `Pedestal.INFO_DISTANCE`), zeigt sie grün +/rot - , was das Item ändern würde (`RunState.preview_item`, Synergien eingerechnet); Herzen, blaue Herzen, Schüsse, Bomben, Schlüssel erscheinen dann als Extra-Zeilen. Über dem Podest schweben Name und Beschreibung des Items.
- **DPS-Anzeige** oben in der Mitte unter dem Boss-Balken (`scenes/ui/hud/dps_meter.gd`, `DpsMeter`, zeichnet den Text selbst): rollender Schaden je Sekunde der letzten 3 s (`Dungeon.enemy_damaged`; ein frischer Kampf zählt über seine eigene Länge, mindestens 1 s); angezeigt wird der **höchste** Wert des Kampfes (Zahl zählt hoch), nach 1,5 s ohne Schaden wieder 0 und blass (`reset_after`). Stufen in `player.json` `dps_meter` `tiers` (Kupfer ab 0, Bronze 4, Eisen 8, Silber 14, Gold 22, Kristall 35): je Stufe Farbe, Größe, Leuchten, Welle, Glanz-Streifen, Zittern, Funken, Regenbogen (Kristall); beim Erreichen einer höheren Stufe Ton (`audio.json` `dps_up`, höher je Stufe, ab Gold dazu `dps_up_big`), Aufblitzen, Funken-Explosion; jeder Treffer pumpt die Zahl kurz auf.
- Pause zeigt die aktuellen Werte und Synergien.
- Herzanzeige: rote Herzen (voll, halb, leer), danach blaue Herzen (`RunState.blue`).

## Sprache und Ton

- `scripts/core/language.gd` (aus Smithy, ohne ContentDB), `scripts/core/audio_manager.gd` (verkleinert), `data/audio.json`. Siehe `docs/SPRACHEN.md`.

## Tests

`bash assets/_reference/run_tests.sh [Name]`: Kompilier-Check aller Skripte/Szenen, `test_floor_layout`, `test_run_state`, `test_content`, `test_language`, `test_dungeon_play` (echte Run-Szene: Kampfraum, echter Schuss, Strahl, Bombe, Boss, Falltür, Tod).

## Fortschritt und Lexikon (Progress, LexiconWindow)

- **Dateien:** `scripts/systems/progress.gd` (statische Klasse, `user://progress.cfg`), `scenes/ui/menus/lexicon_window.tscn/.gd`, Knopf „Lexikon“ im Hauptmenü
- Gemerkt über alle Runs: aufgehobene Items (`discover`, in `RunState.add_item`), Kills (`add_kills`), besiegte Bosse (`beat_boss`, beide in `Dungeon._on_enemy_died`), Siege (`add_win`, `RunScene`). Jede Änderung wird sofort gespeichert.
- Items mit `unlock` sind gesperrt, bis die Bedingung erfüllt ist; `RunState.pick_item` lässt gesperrte weg. Jede Zähl-Funktion gibt die neu freigeschalteten Ids zurück → `RunState.unlocked` → HUD-Banner „Freigeschaltet: …“.
- Wer im Run den Testraum betritt, setzt `record_progress = false`: der Rest des Runs zählt nicht.
- Lexikon: alle Items als Bilder (Reihenfolge wie in `items.json`). Entdeckt: Bild, Name, Wirkung, bekannte Synergien. Sonst dunkel mit „???“; gesperrte rötlich mit der Bedingung und dem Stand („Besiege 200 Gegner (37 / 200)“).
- Testraum: 24 Items pro Seite, blauer Sockel „Nächste Seite“.

## Ebenen und Themen

- `data/floors.json`: `themes` (Name, Texturen, Musik, Licht, Gegner, `bosses`) und `floors` (6 Stück, je `theme`, Raumzahl, `hp_mult`). `Content.floor_data` mischt beides (Ebene gewinnt). Das Thema wechselt alle zwei Ebenen, die zweite Ebene eines Themas hat mehr Gegner-Leben (`hp_mult`).
- Der Boss wird beim Bau der Ebene zufällig aus `bosses` gewählt (`Dungeon.boss_id`).
- Nur der eigene Raum und seine Nachbarn sind sichtbar (`Dungeon._show_near`), der Rest wird nicht gezeichnet.

## Besondere Räume

- `FloorLayout.add_extras` (eigener Zufall, damit die normalen Räume pro Seed gleich bleiben): **Geheimraum** (berührt ≥ 2 Räume, nicht den Boss), **Opferstein** (Chance `sacrifice.room_chance`, Sackgasse an einem normalen Raum), **Sonderraum** hinter dem Boss.
- Versteckte Türen (`Door.hidden`): ein echtes Wandstück mit derselben, an der Welt ausgerichteten Textur füllt die Öffnung, ohne Rahmen und Gitter. Eine Explosion in der Nähe öffnet die Geheimraum-Wand (`Dungeon.explode`), die Karte zeigt solche Räume erst nach dem Betreten.
- **Beute am Boden verteilt sich** (2026-11-30): `Pickup._spread` schiebt Pickups, die dichter als `SPREAD_DISTANCE` (0,6 m) liegen, langsam auseinander (`SPREAD_SPEED`), nur innerhalb `spread_rect` (von `Dungeon._spread_rect`: Raum-Innenfläche; Räderkluft leer = bleibt liegen) und nicht in Steine, Kisten, Deko (`_blocked_at`). Vom Loch nach unten (`DungeonRoom.trapdoor`, gesetzt in `_boss_rewards`) rutschen sie bis `HOLE_CLEAR` (1,4 m) weg. Test: `test_pickup_spread_play`.
- Geheimraum: ein Item aus dem Pool `secret` (Items mit `"secret": true`) und drei Pickups.
- Opferstein: Drauftreten kostet ein ganzes Herz (tötet nie), Belohnung nach `sacrifice.rewards` (n-tes Opfer, Chance).
- Nach dem Boss würfelt `RunState.roll_special_room`: Chance steigt 33 → 66 → 100 % pro Ebene ohne Sonderraum, rote Herzen verloren = halbe Chance. **Glutpakt** (Pool `pact`, Preis in Herz-Containern, `RunState.take_pact`) oder **Schrein** (Pool `shrine`, gratis, + ein blaues Herz). Nach dem ersten Pakt kommen nur noch Pakte.

## Neue Item-Mechaniken (Kurzüberblick)

- **Glück** (`luck`): mehr Beute (Raum und Gegner) und jeder Zufallseffekt `chance` +4 % je Punkt (`ShotStats.chance/roll`).
- **Zufallseffekte** (`chance`): pro Schuss gewürfelt (`ShotStats.roll_flags`), mehrere Items mit demselben Effekt stapeln sich. Der Strahl nutzt nur feste Flags.
- **Gegner-Effekte** (`Enemy.afflict`): poison, burn, slow, freeze, fear, daze; Bosse nur kurz eingefroren/verängstigt.
- **Schuss:** spectral, back, cross, shrink, burst, overkill, alternate. **Bomben:** `bomb_size`, bomb_ring, blast_heal.
- **Verteidigung:** damage_cap, dodge (Chance), `guard_time`, thorns, still_guard, regen, kill_heal, double_heal, desperate, fury, small, stomp, extra_life, blue_burst.
- **Geld:** discount, magnet, choice (zwei Boss-Items), `spawn` (Pickups beim Aufheben).
- **Begleiter-Funken** (`helpers`): kreisen um den Spieler (seit 2026-12-03, vorher folgten sie; `player.json` `helper_orbit`, `helper_speed`, `helper_height`) und schießen auf den nächsten Gegner (`Weapon._update_helpers`). Ihr Körper (`helper_body`) lässt Gegner-Schüsse zerplatzen (`Weapon._block_shots`).
- **Moppel** (`guardians`, Item `moppel`, 2026-12-03): dicker Begleiter (`scenes/actors/fat_companion.gd`, `FatCompanion`, Bild im Code gezeichnet, Icon `items/moppel.png`), kreist langsam andersherum (`guardian_orbit`, `guardian_speed`) auf Brusthöhe; jeder Gegner-Schuss, der seinen Bauch (`guardian_body`) berührt, zerplatzt (Plopp, er quetscht sich). Er nimmt keinen Schaden.
- Obergrenzen: Laufen `move_speed_min/max`, Schussrate `fire_delay_min` (`player.json limits`).
- HUD links: Tempo, Schaden, Schüsse/s, Reichweite, Schusstempo, Glück, Sonderraum-Chance.
- Neue Freischalt-Arten: `best` (hearts, coins, blue, clean_floors, pacts, floor) und `fast_win` (Minuten).
- **Freischaltungen wie in Isaac (2026-11-28):** etwa die Hälfte der Relikt-Items ist gesperrt (`docs/FREISCHALTUNGEN.md`). Arten `kill` (Gegner so oft besiegen, `Progress.add_enemy_kill`), `count` (Zähler über alle Runs: `Progress.add_count`, im Run über `RunState.count`, nicht im Testraum), `best` mit `kills_run` und `loot:<id>` (`RunState.note_loot` beim Aufheben). Todesart: `Player.take_hit(halves, cause)` merkt `RunState.last_hit_cause` („trap“ für Fallen, Pfeile, Stachelsteine, Abgrund; „bomb“ für eigene Bomben); `Run._on_died` zählt deaths/deaths_trap/deaths_bomb. Egons Hebel, Kaufen (ab R3 selten) und Tausch zählen in `MetaState`. Was außerhalb des Runs aufgeht (Tod, Laden), merkt sich `Progress` (`take_fresh`) und der Laden zeigt oben „Freigeschaltet: …“; im Run zeigt das HUD das Banner (`RunState.announce` nimmt es aus der Liste).

## Bosse (BossBrain)

- **Dateien:** `scenes/actors/boss_brain.gd`, Daten `enemies.json` (`attacks`, `traits`)
- Jeder Boss hat eine eigene Reihe von Angriffen (Test: keine zwei gleich). Angriffe: dash, charge (bis zur Wand, dann betäubt = doppelter Schaden), summon, rat_wave, ring, spray, spiral, burrow, leap, teleport (hinter den Spieler), phase (unsichtbar), mirror (Feuerbälle fliegen zurück), web (verlangsamt), axes (kommen zurück), boulder (zerplatzt), skulls (verfolgen), march (Schusswand mit Lücke). Unter halbem Leben schneller und mehr Schüsse.
- **Minotaurus-Kette (`minotaur`, Angriff `chain`, 2026-12-03):** Er holt aus (wackelt, Kette rasselt in 3D aus seiner Richtung), eine dünne Linie zeigt, wohin er wirft, und folgt dem Spieler; die letzten `lock` Sekunden steht sie still und blinkt rot (Piepen). Dann fliegt der Haken sehr schnell (`speed` 24 m/s): ausweichen = genau beim Blinken zur Seite (oder Dash). Trifft er, kostet es `damage` halbe Herzen und der Spieler hängt an der Kette (`scenes/actors/boss_chain.gd`, `BossChain`; `Player.tether_to`): nie weiter als `length` m von der Boss-Mitte, weiter weg wird er herangezogen (auch mitgeschleift, wenn der Boss anstürmt). Treffbar ist nur das Stück am Knöchel (`zone` m, höchstens das untere 60 %), also nach unten schauen: Feuerbälle/Pfeile (`Projectile`), Strahl, AK und Schwerthieb nach unten zählen. `hp` Leben, jeder Treffer klirrt; bei 0 reißt sie. Nach `max_hold` s rostet sie von selbst ab, stirbt der Boss, fällt sie ab. Immer nur eine Kette. Hinweis beim ersten Mal: „Angekettet! Schau nach unten und schieß die Kette ab!“. Werte: `enemies.json` `minotaur.chain`.
- **Varriks Rauchbombe (`bandit_varrik`, Angriff `smoke`, 2026-12-03):** Lunte zischt über seiner Hand (`aim` s, er wackelt), das Ziel folgt dem Spieler, die letzten `lock` s steht es still: Piepen und rote Scheibe (`radius`) am Boden. Die Bombe fliegt im Bogen (`flight`, `arc`) und platzt in eine Wolke (`cloud_time` s; `scenes/actors/boss_smoke.gd`, `BossSmoke`). Wer drin steht: `Player.blind(blind, clear)`; das HUD zeigt `Player.blindness()` als Rauch über dem ganzen Bildschirm (`scenes/ui/hud/smoke_screen.gd` + `.gdshader`, über dem roten Treffer-Blitz, unter dem Fadenkreuz). Direkter Treffer = `damage`. Ab Phase 2 `bombs_angry` Bomben, `spread` m auseinander. Werte: `enemies.json` `bandit_varrik.smoke`.
- **Eisenfausts Schwerthieb (`bandit_grimbald`, Angriff `slash`, 2026-12-03):** Aufladen `charge` s (wackelt, schwillt, Schaben steigt), eine Linie am Boden vom Boss durch den Spieler bis zur Wand (`BossSlash`, `scenes/actors/boss_slash.gd`), die letzten `lock` s still, breit (`width`) und rot blinkend (Piepen). Dann der Hieb: Wusch, Knall, Wackeln, eine senkrechte Klinge aus Licht läuft mit `speed` m/s die ganze Linie entlang; wer beim Vorbeilaufen näher als `width`/2 an der Linie steht, nimmt `damage`. Reichweite = der ganze Raum. Ab Phase 2 `fan_angry` Hiebe, `fan_angle` Grad auseinander. Werte: `enemies.json` `bandit_grimbald.slash`.
- **Torwächter (`gate_warden`, Höllentor, 2026-11-28):** Phase 1 normal angreifbar. Ab Phase 2 (`orb_guard` `from_phase`) hält ein Schild (blauer Schimmer, Treffer klirren, Hinweis „Ein Schild! Schlag die Kugel zurück!“). Angriff `return_orb`: eine große rote Kugel (`scenes/actors/return_orb.gd`, `ReturnOrb`) wächst vor ihm (Brummen, er wackelt) und fliegt langsam auf den Spieler. Ein Feuerball, der sie berührt, schlägt sie wie eine Billardkugel weg (`ReturnOrb.bat`: Abprall an der Treffer-Normalen, Mitte = gerade zurück, Rand = schräg), jedes Mal etwas schneller; sie wird golden, prallt `bounces`-mal von Wänden ab und trifft den Boss (`Enemy.take_orb_hit`: `boss_damage` × volles Leben, dann `stun` Sekunden betäubt, Schild aus, doppelter Schaden) oder Helfer. Die rote Kugel zerplatzt an der Wand in Schüsse. Phase 3: der Boss schlägt sie manchmal einmal zurück (`boss_returns`, `return_chance`). Immer nur eine Kugel; `phase_sets` legt die ganze Angriffsliste je Phase fest. Bomben treffen den Schild nicht.
- Ein Boss kommt pro Run nicht zweimal (`RunState.fought_bosses`).

## Gegner-Verhalten

- `leap`: duckt sich, springt hoch auf den Spieler. `burrow`: gräbt sich ein, rote Markierung, kommt unter dem Spieler heraus. `front_guard`: von vorne unverwundbar, dreht sich langsam.
- `voice`: eigener Treffer- und Todes-Laut, im Code erzeugt (`scripts/systems/sound_synth.gd`, `AudioManager.play_stream`). Der Spieler hat auch eine (`player.json voice`).
- `cries` (Tierlaute, `Enemy.cry`): `idle` ab und zu (alle Gegner zusammen höchstens alle 0,7 s), `wake` beim Aufwachen, `near` wenn der Spieler nahe kommt, `attack` kurz **vor** dem Angriff (Ducken vor dem Sprung, 0,45 s vor dem Schuss, Schildstoß, 0,5 s vor jedem Boss-Angriff). Weiter weg = leiser (0,8 dB je Meter ab 2 m). Bisher nur das Thema Rattenkeller (Ratten, Fledermaus, Spinne, 3 Bosse).

## Charaktere

- **Dateien:** `data/characters.json`. Kein Auswahlfenster mehr: der Charakter eines Runs ist die Klasse der angelegten Waffe (`MetaState.run_character`, `gear.json` `class`); ohne Waffe oder solange die Klasse gesperrt ist (`Progress`), der erste Charakter (Magier).
- Die Hauptwaffe ist ein **normales Item** (`start_items`, `RunState._add_start_items`): Magier = Glutstab (Feuerbälle), Bogenschütze (nach einem Sieg) = Jagdbogen (aufladen, viel Reichweite, Pfeil-Bild), Krieger (Ebene 3 erreicht) = Kriegerschwert (Schwung). Sie steht im Inventar, kombiniert sich mit anderen Items über Synergien („Waffen kreuzen“) und bleibt im Testraum beim Leeren. Die Start-Waffen liegen auch im Item-Raum, so findet z. B. der Magier das Schwert. Der Charakter selbst gibt nur noch Herzen (stats/flags dort gehen weiter).
- Waffen kreuzen: **Feuerhieb** (Schwert/Glutschwert/Kriegsaxt + Glutstab/Feuerstab/Höllenstab, Flag `fire_slash`): jeder Schwung schickt ein gebogenes Feuerband nach vorne (`scenes/actors/fire_slash.gd`), Weg = Schwert-Reichweite + Feuer-Reichweite, Schaden x `fire_slash_damage`, trifft jeden Gegner einmal, schlägt Gegner-Schüsse weg, endet an Wand/Stein.
- Das Bild in der Hand ist das neueste Nahkampf-Item (`hand`, sonst `icon`; `Weapon._update_blade_picture`).
- Freischalten über dieselben Bedingungen wie Items (`Progress.meets`).

## Nahkampf, Wurfsterne, Dash

- `mode: melee` (`Weapon._swing`): ein Schnitt von links nach rechts (die Klinge fährt durchs Bild), trifft alle Gegner im Halbkreis vor dem Spieler (`melee_arc` 180°, mehr Schüsse machen ihn nicht breiter), schlägt Gegner-Schüsse weg. Keine Funken und keine Explosionen (auch nicht mit `explosive`). Reihenfolge: Strahl > Bomben > Nahkampf > Feuerball.
- `bleed`: Blutung stapelt sich (bis 5). `shuriken`/`arrow`: nur das Bild des Schusses.
- Shift: `dash` (Sprint, kurz unverwundbar) oder `blink` (Teleport zum Fadenkreuz). Zahlen in `player.json effects`.
- `body` (Größe): Trefferfläche, Augenhöhe; `body_mult` mehrerer Items multipliziert sich (0,5–1,7).

## Räume

- Keine Decken. Steine 1,9 m hoch (man schießt nicht darüber). Muster je Ebene (`floors.json rock_patterns`, `scenes/run/room_patterns.gd`): scatter, walls, pillars, ring, corners, columns, checker; die Wege zwischen den Türen bleiben frei. Jede zweite Ebene eines Themas hat eigene Boden-, Wand- und Steinbilder.
- Ende-Bildschirm: Werte in zwei Spalten, Items scrollbar.
- Items haben eine Kategorie (offensiv / defensiv / utility), Liste: `docs/ITEMLISTE.md`.

## Beute und Inventar (Bag, Pickup, BagWindow) – 2026-11-26, `feature/beute-inventar`

- **Dateien:** `scripts/systems/bag.gd` (`Bag`), `scenes/objects/pickup.gd` (Art `loot`), `scenes/run/dungeon.gd` (`_drop_enemy_loot`, `drop_loot`, `drop_from_bag`), `scenes/ui/hud/bag_window.gd` (`BagWindow`, im Code gebaut), `scripts/systems/rarity.gd` (`Rarity`, Farben aus Smithy), Daten `data/loot.json`, `data/meta.json` „bag“
- Jeder Gegner würfelt beim Tod jede Zeile seiner Beute-Tabelle (`loot.json` „enemies“) einzeln (`chance` + Glück × `luck_bonus`), Menge `amount` [min, max]. Die Beute liegt als `Pickup` am Boden.
- Drüberlaufen legt sie in die Tasche (`RunState.bag`): erst auf gleiche Stapel (höchstens `stack`), dann in leere Plätze. Passt nichts mehr: Meldung „Inventar voll!“, die Beute bleibt liegen. Nach dem Tod wird nichts mehr aufgehoben.
- **Tab** (`Controls.BAG`) öffnet das Inventar und hält das Spiel an. Rahmen in Seltenheitsfarbe, Anzahl unten rechts, unten die Beschreibung des Platzes unter der Maus. Drag & Drop (`set_drag_forwarding`): auf einen Platz = stapeln oder tauschen (`Bag.move`), auf den dunklen Hintergrund = vor dem Spieler auf den Boden (`Dungeon.drop_from_bag`). Fallengelassenes wird erst wieder aufgehoben, wenn man einmal 1,6 m weg war.
- Der **sichere Platz** (`safe_slots`, goldener Rahmen) wird nur von Hand gefüllt; beim Tod bleibt nur er (`Bag.lose_unsafe`).
- Das **Geldbündel** zeigt `RunState.coins` (kein Platz der Tasche). Münzen gehen jetzt bis 9999 (`MAX_COINS`); `per_coin`-Items zählen höchstens 99.
- **M** ist jetzt die Karte (vorher Tab).

## Spielstand zwischen Runs (MetaState) – 2026-11-26, `feature/beute-inventar`

- **Dateien:** `scripts/systems/meta_state.gd` (statische Klasse, `user://save_<a|b|c>.cfg`), Daten `data/meta.json` „money_box“
- **Drei Spielstand-Plätze** A, B, C (`SLOTS`), je Platz genau ein Spielstand. Der gewählte Platz steht in den Einstellungen (`save`/`slot`). `has_save`, `peek` (Tag und Gold eines Platzes für die Auswahl), `start_new` (Neues Spiel: Platz beginnt bei Tag 1).
- Gespeichert wird am Ende jedes Tages (`end_run`, nach der Nacht mit Egons Griff in die Dose) und wenn Gold das sichere Zuhause verlässt (`take_purse_for_run`, `deposit`, `withdraw`), damit Beenden nie Gold verdoppelt. Ein Run selbst wird nie gespeichert.
- `purse` (Gold bei sich), `box` (die Dose), `stash` (mitgebrachte Beute), `day` (ein Run = ein Tag), `last_theft`.
- `Game.start_new_run` nimmt die Geldbörse mit in den Run (`take_purse_for_run` → `RunState.bring_gold`).
- Run-Ende (`RunScene`): Sieg → `end_run(coins, ganze Tasche)`, Tod → `end_run(0, nur sicherer Platz)`. Wer den Run über das Hauptmenü verlässt, verliert die mitgenommene Geldbörse auch.
- `end_run` beginnt einen neuen Tag und würfelt den Diebstahl (`roll_theft`): bis `limit` nie; darüber `steal_all_chance` = alles, `steal_part_chance` = ein Anteil (`steal_part_share`) des Geldes über dem Limit.
- `deposit` / `withdraw` prüfen die Menge (≤ 0 oder zu viel = abgelehnt). Noch kein Bildschirm dafür (kommt mit dem Laden).

## Spielstand-Wahl, Intro, Laden, Dungeon-Brett – 2026-11-26, `feature/intro-laden`

- **Dateien:** `scenes/ui/main_menu/slot_select.gd` (`SlotSelect`), `scenes/story/intro.tscn/.gd` (`Intro`), `scenes/story/waving_hand.gd` (`WavingHand`), `scenes/shop/shop.tscn/.gd` (`MerchantShop`), `scenes/shop/dungeon_board.gd` (`DungeonBoard`), Daten `data/dungeons.json`
- **Hauptmenü:** Sprache (erster Start) → Spielstand-Wahl A/B/C (einmal je Programmstart, `MainMenu.slot_chosen`) → Schmiede-Tür → Amboss-Menü. „Weiter“ steht oben, nur wenn der Platz einen Spielstand hat. „Neues Spiel“ fragt bei einem belegten Platz nach („überschreiben?“), dann wird es schwarz → Intro.
- **Intro** (Einsteiger-Szene, Skizze `assets/_reference/vorlagen/intro_skizze.png`): kurz schwarz, dann hell; draußen vor der Felswand (`mine/cliff_open.png`) mit dem Dungeon-Eingang, davor ein glühender Weg (gezeichnet). Links daneben Egon an seinem Stand, er winkt (`WavingHand`) und ruft dich (`story.json` `intro_call`). Drei Bilder (`ZOOMS`): man geht in zwei Schritten auf ihn zu (Zoom mit Wippen), dann stellt er sich vor (`intro`). Danach schwarz → Laden. Leertaste/Klick = nächster Satz, Esc = überspringen.
- **Laden:** siehe „Egons Laden“ unten.
- **Dungeon-Brett** (wie das Brett der Abenteuergilde in Smithy): links Reiter je Gebiet (`region`) mit seinen Dungeons, rechts Name, Stufe, Anzahl Ebenen und Gebiete (aus `floors.json`), Beschreibung, „Betreten“ → sofort der Run (Charakter = Klasse der angelegten Waffe, `MetaState.run_character`). Bisher spielen alle Dungeons die Ebenen aus `floors.json`.

## Egons Laden, Ausrüstung, Sprechfenster – 2026-11-26, `feature/laden-tutorial`

- **Dateien:** `scenes/shop/shop.gd` (`MerchantShop`), `shop_slot.gd` (`ShopSlot`), `hero_panel.gd` (`HeroPanel`), `scenes/story/dialog_box.gd` (`DialogBox`), `scripts/systems/shop_goods.gd` (`ShopGoods`), `MetaState`; Daten `data/gear.json`, `data/shop.json`, `data/story.json`; Skizze `assets/_reference/vorlagen/laden_skizze.png`
- **Aufbau** (640×360 in der Mitte): oben Egons Tisch (5×2 `ShopSlot` mit Preis), rechts daneben der Hebel (`fortress/lever_up/down.png`) mit dem heutigen Preis darunter, links die Helden-Ansicht (`HeroPanel`: Silhouette `ui/doll.png`, ein Platz je `gear.json` `slots`, leer mit Hinweisbild), unten das Inventar (`MetaState.stash`, 8 Spalten, wächst mit), in der Mitte Egons Sprechfenster, rechts Egon. Oben links Tag und Gold, unten links „Hauptmenü“, unten rechts „Dungeons“.
- **Regeln** (nur in `MetaState`/`ShopGoods`): Hebel `pull_lever` (Preis `roll_prices` nach Zügen heute, der erste am Tag gratis, ohne Gold abgelehnt) → `ShopGoods.roll`: `goods_count` Sachen aus `pool` auf zufälligen Plätzen, Seltenheit aus `rarity_weights`, Preis = `price` × `rarity_price`. `buy` (Gold prüfen, Ware ins Inventar), `equip` (nur Ausrüstung, Altes zurück ins Inventar), `unequip`. Ein neuer Tag (`end_run`) setzt die Hebel-Züge zurück; der Tisch bleibt liegen.
- **Ausrüstung** im Inventar: `{id, count 1, rarity}`, getragen: `equipment` = Platz → `{id, rarity}`. Werte = `gear.json` `stats` × `rarity_stats`.
- **Ausrüstung im Run** (`RunState.use_gear`, aufgerufen von `Game.start_new_run`): `shield_hearts` werden weiße Schild-Herzen (`RunState.shield`, halbe Herzen, gerundet): Treffer nehmen sie vor blauen und roten, sie heilen nicht nach. Alle anderen Werte (Waffe: Schaden) zählen wie ein Item den ganzen Run. Jedes Kupfer-Rüstungsteil = ½ Schild-Herz; die `HeartBar` zeigt sie weiß hinter den blauen.
- **Bedienung:** Hebel anklicken (Tisch klappt um, Ware ploppt auf); Ware anklicken = kaufen (fliegt ins Inventar); Ausrüstung im Inventar anklicken = anlegen (fliegt an die Figur); Platz an der Figur anklicken = ablegen. Egon kommentiert (`story.json` `barks`).
- **Erster Besuch** (`tutorial_done` = false): alles gesperrt, Egon redet (`tutorial_*`), der Hebel leuchtet, er zieht ihn (`lay_tutorial_table`, `shop.json` `tutorial.goods`), seine Geschenke (`tutorial.gifts`) leuchten auf, er kauft sie (gratis) ins Inventar, zieht sie dir an und schickt dich los: das Dungeon-Brett geht auf und lässt sich nicht schließen (`DungeonBoard.forced`, Esc und „Schließen“ aus).
- **`DialogBox`:** Gesicht (Ausschnitt aus `story.json` `portrait`), Name, Text tippt sich; `speak(lines)` wartet auf Leertaste/Enter/Klick (erster Druck zeigt den ganzen Satz), `bark(line)` wartet nicht.

## Dungeon: Flucht, Münzen, Tab-Karte, HUD – 2026-11-26, `feature/dungeon-flucht`

- **Ausgang im Startraum** (`scenes/objects/dungeon_exit.gd`, `DungeonExit`): seit 2026-11-28 nur auf 20 % der Ebenen (`floors.json` `exit.chance`, je Ebene `exit_chance`; eigener Zufall `Dungeon._rolls_exit`, die Räume bleiben gleich), sonst gibt es kein Entkommen. Eine Leiter mit Tageslicht in der hinteren linken Ecke (Ecken haben nie Türen), Schild „Ausgang“. Drauftreten → `Dungeon.exit_entered` → `RunScene` hält das Spiel an und fragt „Flüchten / Weiterkämpfen“. Flüchten = wie ein Sieg: Münzen und ganze Tasche nach Hause (`MetaState.end_run`), End-Bildschirm „Geflüchtet!“. Nach „Weiterkämpfen“ fragt die Leiter erst wieder, wenn man weggegangen ist.
- **Tod** unverändert (Entscheidung 2026-11-26): Münzen und Tasche weg, nur der sichere Platz bleibt.
- **Münzen:** eine aufgehobene Münze ist `player.json` `coin_pickup` [8, 12] wert (`RunState.pick_up_coin`, gewürfelt mit dem Seed des Runs).
- **Tab** (`BagWindow`): links die Ausrüstung von zu Hause (`HeroPanel`, nur Anzeige) und darunter die Werte des Runs (Schaden, Angriffstempo, Tempo, Glück, Reichweite), in der Mitte die Tasche, rechts die ganze Ebene (`Minimap` mit `always_big`, so weit rausgezoomt, dass alle bekannten Räume passen), unten die Items des Runs groß (26 px) mit Name und Beschreibung beim Drüberfahren.
- **Tausch-Seite im Tab** (2026-11-30, `feature/brett-gegner-lexikon`): links oben im Tab-Fenster der Knopf „Tausch“ zeigt statt der Tasche Egons Tausch-Angebote (`TradePanel.show_only`, `BagWindow.show_trade`), nur zum Ansehen: gezählt werden Lager und Behälter zu Hause (`Trades.stash_count`) plus die Tasche des Runs (die Heim-Tasche nicht, sie ist die Tasche des Runs); ✓ = alles da, „Tauschen“ nur bei Egon. Ein zweiter Klick („Inventar“) und jedes neue Öffnen zeigen wieder die Tasche; das Fenster behält seine Größe (Test `test_trade_page_play`).
- **HUD:** oben links größere Herzen (`HeartBar` 28 px), darunter nur Bomben und Schlüssel; die Münz-Anzeige (Geld steht im Inventar beim Geldbündel) und die Werte-Spalte links sind weg (Werte stehen im Pausenmenü).

## Einstellungen und Spielstände löschen – 2026-11-26, `feature/spielstand-einstellungen`

- **Spielstand löschen:** unter jedem belegten Platz der Spielstand-Wahl ein Knopf „Löschen“, nach Rückfrage `MetaState.delete_slot` (Datei weg).
- **Einstellungen** (`scenes/ui/menus/settings_window.gd`, im Code gebaut, Reiter wie in Smithy):
  - Grafik: Anzeige Fenster / Rahmenlos / Vollbild, Fenstergröße (nur im Fenster), VSync, Sichtfeld 60–100° (`DisplaySettings`, `scripts/core/display_settings.gd`; der Spieler hört auf `Game.fov_changed`), Seitenverhältnis gestreckt (siehe unten), Sprache (nur Hauptmenü).
  - Audio: Lautstärke, Musik, Effekte.
  - Steuerung: Maus und die erste Taste jeder Aktion in `Controls.REBINDABLE` (Taste anklicken, neue drücken, Esc bricht ab); eine Taste, die schon eine andere Aktion hat, wird dort weggenommen (die bekommt ihren Standard zurück); „Standard wiederherstellen“. Gespeichert in `settings.cfg` Abschnitt `keys`; Pfeiltasten und Maustasten bleiben fest.

## Item-Raum nur mit Schlüssel – 2026-11-26, `feature/item-raum-schluessel`

- Ebene 1 hat keinen Item-Raum (`floors.json` `"item_room": false` → `FloorLayout.remove_item_room`, der Raum wird ein normaler Raum; die Karte bleibt für denselben Seed gleich). Ab Ebene 2 steht `item` in `key_doors`: die Tür geht nur mit einem Schlüssel auf, drin liegt ein zufälliges Item aus dem Item-Pool auf einem Sockel.
- **Erste Ebene des ersten Dungeons klein (2026-11-27):** höchstens 6 Räume: Start, 3 normale, Boss, sicherer Opferraum. `floors.json` je Ebene: `shop_room: false` (kein Shop, `FloorLayout.generate(rng, n, dead_ends)` braucht dann eine Sackgasse weniger), `secret_room` / `special_room: false` (`add_extras`), `sacrifice_chance` (überschreibt `sacrifice.room_chance`; findet sich keine Sackgasse an einem normalen Raum, kommt der Opferraum an den Start-Raum).

## Gold in der Tasche – 2026-11-26, `feature/geld-in-tasche`

- Das Gold des Runs ist das Material `gold` (`loot.json`, Stapel bis 999 über `stack`) in der Tasche: fallen lassen, umsortieren, in den sicheren Platz legen wie alles andere. `RunState.coins` zählt nur das Gold in der Tasche (eine Quelle); `add_coins` legt hinein (gibt zurück, was nicht passt), `spend` nimmt heraus (`Bag.remove`, normale Plätze zuerst). Das Geldbündel-Feld im Tab-Fenster ist weg.
- Münzen auf dem Boden werden beim Anfassen zu 8–12 Gold für die Tasche; ist sie voll, bleibt das Gold liegen („Inventar voll!“).
- Run-Ende: Gold aus der Tasche geht in die Geldbörse zu Hause (`MetaState.end_run`), nicht ins Inventar. Beim Tod nur das Gold im sicheren Platz.
- **End-Bildschirm** (2026-11-26): keine Knöpfe mehr. Nach 0,6 s blinkt „Klicken, um weiterzumachen“; ein Klick oder eine Taste, und man wacht vor Egon auf (`Game.to_shop`). Ins Hauptmenü geht es aus dem Laden. Seit 2026-11-30: **R** = direkt wieder in denselben Dungeon (`Game.go_straight_back`), nur wenn `Game.can_go_straight_back` (Tour und Führung vorbei, kein Rubin, keine Trank-Vorführung, kein kaputtes Relikt, keine neue Quest, Dungeon offen); der Hinweis sagt es dann.
- **Weiche Übergänge** (2026-11-30): `Game._fade_to` blendet 0,2 s ab (auch bei angehaltenem Spiel), wechselt die Szene und blendet wieder auf (`FadeLayer`, Ebene 128, schluckt Klicks nur während des Abblendens). Gilt für Hauptmenü, Intro, Laden und Run-Start; Falltür und Admin-Reise bleiben harte Schnitte. `Game.run` wechselt erst beim Szenenwechsel (alte Szene sieht nie einen leeren oder fremden Run).
- ~~**Kleiner Rucksack** (2026-11-26)~~ ersetzt durch das Raster-Inventar (2026-11-27, unten): im Run nur 4 Plätze plus sicherer Platz (`meta.json` `bag.slots` 4), Beute stapelt nicht (`bag.stack` 1), nur Gold stapelt (bis 999). Zu Hause im Laden ist das Inventar weiter groß und wächst mit.

## Relikte – 2026-11-26, `feature/relikte`

- **Daten:** `data/relics.json`: `items` (Item-Id → Stufe 1–4; nur gelistete Items können Relikte werden, die Startwaffen nicht), `tiers` (je Stufe `dungeons` = Runs Haltbarkeit, 0 = für immer, `price`, `rarity` = Rahmenfarbe, `weight` = wie oft auf dem Tisch), `table_chance` (je Hebel-Zug). Erste Stufen per Faustregel aus den Item-Werten vergeben (schwach = +Herz/Tempo/Reichweite → 1, Schaden → 2, Flags/Multiplikatoren → 3, Mehrfachschuss/Modus/geheim → 4).
- **Freischalten:** ein Item, das einmal aufgehoben wurde (`Progress.discover`, steht im Lexikon), kann ab dann als Relikt auf Egons Tisch liegen (`ShopGoods.pick_relic`).
- **Kaufen und Anlegen:** wie Ausrüstung (`MetaState.buy` / `equip`); Relikte gehen in den Platz `relic` (`gear.json` slots). Im Inventar und am Helden `{id, relic: true, left}` (`left` -1 = für immer).
- **Im Run:** `RunState.use_gear` fügt das Relikt als sein Item hinzu (zählt für Synergien, steht in der Item-Leiste).
- **Haltbarkeit:** `MetaState.end_run` zieht dem angelegten Relikt einen Run ab; bei 0 ist es kaputt (`broken_relic`), Egon sagt es beim nächsten Laden-Besuch (`story.json` `barks.relic_broken`).

## Stufen und Skillbaum – 2026-11-26, `feature/level-skillbaum`

- **Stufen** (`data/levels.json`, `Skills`, `MetaState.level/exp_points/skill_points/add_exp`): jeder Kill gibt EXP (`RunState.add_kill_exp`, Boss mehr), gutgeschrieben am Ende jedes Runs (Tod, Flucht, Sieg; `RunScene`). Start mit Stufe 0 und 0 Skillpunkten; Stufe 1 braucht 64 EXP, Stufe 2–4 je 90 (`exp_table`, nach dem ersten Run ≈ 80 % von Stufe 1, nach dem zweiten Stufe 1 + ≈ 80 %), danach 30 × 1,25^Stufe wie vorher, bis Stufe 30. Jede Stufe +1 Skillpunkt. Laden oben links: Tag, Stufe, EXP; End-Bildschirm: EXP und neue Stufe.
- **Gegner-Skalierung je Dungeon** (2026-11-28, `feature/gegner-skalierung`): `dungeons.json` `damage_mult` (Floor-Wert × Dungeon-Wert in `Content.floor_data`), `Enemy.hit_damage(halves)` = gerundet, mindestens 1, 0 bleibt 0; gilt für Berührung, `shoot_from` (Schuss-Farbe folgt dem Schaden), `fire_beam`, `hurt_player_near`, Säure, Meteoriten, Kralle des Wandgeists. Rechner: `balance.py` `damage_report` (Treffer bis zum Tod je Dungeon). Test: `test_enemy_scaling_play`.
- **Skills und Dungeons** (2026-11-28, `feature/skills-dungeons`): `skills.json` `dungeon` (je Stufe eine Dungeon-Id oder „“): `Skills.dungeon_at`, `Skills.problem` meldet „Dungeon noch nicht offen“ (vor der Spielerstufe), der Baum zeigt „Erst wenn offen: <Dungeon>“ und die Stufe grau. Rechner: `balance.py` `skill_report` (Wert je Stufe), Stufen-EXP wie `Skills.exp_to_next` (vorher brach der Rechner bei den Stufen ab).
- **Skillbaum** (`data/skills.json`, `scenes/shop/skill_tree.gd`, `skill_tree_window.gd`, `scenes/ui/common/pan_zoom_view.gd` aus Smithy Defense): Knopf „Skills (N)“ im Laden. Jeder Skill: Position, Vorgänger, Stufen mit Gold-, Skillpunkt-Preis und Mindest-Spielerstufe. Ziehen in alle Richtungen, Mausrad zoomt, goldener Rahmen = lernbar (`MetaState.buy_skill`, prüft `Skills.problem`).
- **Wirkung im Run** (`RunState.use_skills`, von `Game.start_new_run`): Rucksack-Plätze und sichere Plätze (`Bag.grow`), weiße Schild-Herzen, rote Herzen, Werte (eine Quelle wie ein Item), Gold je Münze. Relikt-Plätze: Reihe unter der Figur (`MetaState.relic_slot_names`, relic_1 … bis 3), Reliktpflege: neue Relikte halten länger (`ShopGoods.make_relic`).

## Verkaufen bei Egon – 2026-11-26, `feature/verkaufen`

- Oben rechts im Laden der Ankauf-Platz: Rechtsklick auf ein Ding im Inventar legt es dorthin (im Inventar abgedunkelt), „Verkaufen: N Gold“ verkauft den ganzen Stapel (`MetaState.sell`), Klick auf den Ankauf-Platz legt es zurück. Preis (`ShopGoods.sell_price`): Beute = `loot.json` `value` × Anzahl; Ausrüstung und Relikte = `shop.json` `sell_share` (30 %) des Kaufpreises.

## Münzsack und Dose im Laden – 2026-11-26, `feature/dose`

- Das Gold zu Hause ist der **Münzsack** im Inventar (Eintrag `gold` im `stash`, immer am Ende; `MetaState.purse` zählt ihn, `_set_purse` schreibt ihn; alte Spielstände mit Zahl „purse“ werden mitgezählt). Er kann nicht verkauft oder angezogen werden.
- **Dose** unten rechts im Laden (`MetaState.box`, Limit `meta.json` `money_box.limit`): darüber „Dose 120/200“, grün bis zum Limit, rot darüber mit „Egon könnte klauen!“ (die Diebstahl-Regel `roll_theft` gab es schon). Münzsack auf die Dose ziehen = alles hinein, Dose ins Inventar ziehen oder anklicken = alles heraus, „+10“ / „−10“.
- **Skillbaum in Gruppen** (2026-11-26, Skizze des Entwicklers): drei Gruppen ohne gemeinsame Wurzel, je mit Überschrift (`skills.json` `groups`): Kampf (Kraft → Leichtfuß → Flinke Hände → Weitblick / Glückspilz), Rucksack (Größerer Rucksack → Geheimtasche), Relikte & Überleben (Zähigkeit → Relikt-Platz → Reliktpflege → Dicke Haut / Goldnase). Beim Öffnen ist der ganze Baum zu sehen (`PanZoomView.fit_view`).

## Laden-Tour mit Leuchten, Chancen-Balken, Lexikon nach Stufen – 2026-11-26, `feature/laden-erklaerung`

- **Tour:** was Egon erklärt, leuchtet (goldene, pulsierende Rahmen, `EgonScenes._explain` / `_spotlight`, `scenes/shop/egon_scenes.gd`): Tisch, Hebel, Ware, Chancen-Balken, Hebel-Preis (Neu-Würfeln), Geschenke, Inventar, Figur, Anziehen/Ausziehen, Münzsack + Goldanzeige (Egon schenkt `shop.json` `tutorial.gold` = 50), Dose, Ankauf, Skills, Dungeons. Texte `story.json` `tutorial_*`.
- **Chancen-Balken** über dem Hebel (`scenes/shop/chance_bar.gd`): Abschnitte je Seltenheit in ihrer Farbe mit „R1 85 % · R2 15 %“, Tooltip mit Relikt-Chance und offenen Relikt-Stufen. Die Chancen hängen von der Spielerstufe ab (`shop.json` `rarity_by_level`, `ShopGoods.rarity_weights/rarity_chances`); am Anfang nur R1 (Kupfer).
- **Relikt-Stufen nach Spielerstufe** (`relics.json` tiers `level`: R1 ab 0, R2 ab 5, R3 ab 10, R4 ab 20; Rahmenfarbe = Stufe). `ShopGoods.pick_relic` nimmt nur offene Stufen.
- **Lexikon** gruppiert nach Relikt-Stufe (R1 … R4 mit Haltbarkeit, dann „Kein Relikt“).

## Gold nur in der Dose, im Dungeon nur Beute – 2026-11-26, `feature/geld-schatulle`

Gilt ab jetzt statt der älteren Abschnitte über Geldbörse, Münzsack und Münzen am Boden.

- **Zu Hause:** alles Gold liegt in der **Dose** (`MetaState.box`, eine Quelle). Es gibt keinen Münzsack im Inventar und keine Geldbörse mehr (`purse`, `deposit`, `withdraw`, `take_purse_for_run` sind weg). Kaufen, Hebel und Skills zahlen aus der Dose, Verkaufen bei Egon füllt sie. Über dem Limit (200) kann Egon jede Nacht klauen: Gold sparen ist ein Risiko. Alte Spielstände: Geldbörse und Münzsack wandern beim Lesen einmal in die Dose (`MetaState._move_old_gold`).
- Im Laden: Gold oben links = Dose; die Dose rechts unten zeigt nur noch „Dose 120/200“ (grün/rot, Warnung), keine Knöpfe und kein Ziehen mehr.
- **Im Dungeon gibt es kein Gold zu finden:** keine Münzen von Gegnern, Steinen, Raum-Belohnungen (`floors.json` `room_drops` ohne `coin`, Chance 0,25) oder am Opferstein (dort jetzt Beute: Kupfererz, Eisenerz, Bernstein). Ein Run startet mit 0 Gold (`player.json` ohne `coins`/`coin_pickup`).
- **Dungeon-Shop:** der Händler dort kauft Beute an. Im Shop-Raum Tab → Rechtsklick auf einen Platz verkauft den ganzen Stapel für den `loot.json`-Wert (+ Goldnase je Stück) (`BagWindow.sell` → `Dungeon.sell_from_bag` → `RunState.sell_from_bag`). Das Gold kommt in die Tasche (auf den Gold-Stapel, sonst in den frei gewordenen Platz). Beim ersten Betreten: „Der Händler kauft Beute: Tab, Rechtsklick“. Außerhalb des Shops verkauft der Rechtsklick nichts.
- Übriges Gold nach dem Run (Sieg, Flucht) → Dose; Tod → weg, außer im sicheren Platz.
- **Münz-Items umgebaut:** `give` kennt `loot` statt `coins` (`{"loot": {"amber": 1}}`; passt es nicht in die Tasche, fällt es auf den Boden, Signal `RunState.loot_overflow`). Wanderbündel → Bernstein, Karawanenrucksack → Wolfsfell, Schatzbeutel → Rubin, Goblinkrone/Silberader → Silbererz, Goldader → Golderz, Glühender Schlüssel → zwei Golderze. Truhenschlüssel ohne Münze. Neue Beute `silver_ore` (15) und `gold_ore` (30). Goldglut/Spardose zählen das Gold in der Tasche (also das Shop-Guthaben).
- **Goldnase** (Skill): `effect` `sell_bonus` statt `coin_bonus`: der Händler im Dungeon zahlt 2 Gold mehr je Beute-Stück.

## Bosse: höchstens 5 Helfer – 2026-11-26, `feature/geld-schatulle`

- `Dungeon.summon` ruft nur, solange weniger als `enemies.json` `summon_max` (5) Helfer gleichzeitig leben (`Dungeon.helper_count` = Gegner außer dem Boss). Gilt für alle Bosse und alle Ruf-Angriffe (`summon`, `rat_wave`).

## Laden-Skills und bessere Chancen beim Neu-Würfeln – 2026-11-26, `feature/laden-skills`

- **Chancen** (`ShopGoods.rarity_weights(pulls_today)`, Prozent je Seltenheit): Grundwerte nach Spielerstufe (`shop.json` `rarity_by_level`), dann die Skills (`effect` `rarity`: so viele Prozent von R1 zur Seltenheit, `Skills.rarity_bonus`), dann das Neu-Würfeln: jeder frühere Zug heute schiebt `reroll_shift` (5) Prozent von R1 zu den selteneren Stufen, die es gerade gibt, verteilt nach deren Chancen (höchstens `reroll_shift_max` 25). R1 bleibt mindestens `r1_min` (10 %). Nur R1 (Stufe 0, ohne Skills): Neu-Würfeln ändert nichts.
- `MetaState.pull_lever` würfelt mit den Chancen des aktuellen Zugs (`ShopGoods.roll(rng, pulls_today)`); der Chancen-Balken zeigt den nächsten Zug (Tooltip nennt die Verschiebung). Neuer Tag = wieder Grundwerte.
- **Skill-Gruppe „Laden“** (`skills.json`, Spalte 6): Mehr Ware (+1 Sache auf dem Tisch je Stufe, `goods_extra`, 3 Stufen) → Glückliches Händchen (+5 % R2 je Stufe, 3 Stufen) → Seltene Ware (+3 % R3 je Stufe, 2 Stufen; R3 also schon vor Spielerstufe 10).
- Egons Tour: neuer Satz beim Neu-Würfeln („Dafür wird die Ware mit jedem Dreh besser.“).

## Vier Dungeons, Materialien, Fallen, Balance – 2026-11-27, `feature/balance`

Zahlen und Ziele: `docs/BALANCE.md`, Rechner `py assets/_reference/balance/balance.py`.

- **Mehrere Dungeons:** `dungeons.json` je Dungeon `floors` (Liste in `floors.json`: `floors` für die Glut, `floors_moor`, `floors_frost`, `floors_vulkan`), `unlock` (`dungeon` = vorher schaffen, `level`), `hp_mult`, `exp_mult`, `shop_mult`. `Content.active_dungeon` (gesetzt von `Game.start_new_run(character, dungeon)`) wählt die Ebenen; `Content.floors(id)` / `Content.floor_data(index, id)` rechnen die Dungeon-Faktoren ein (Leben = Ebene × Dungeon, EXP je Kill × `exp_mult` über `RunState.add_kill_exp`, Run-Shop × `shop_mult` × (1 + `shop.floor_step` × Ebene)).
- **Siege je Spielstand:** `MetaState.win_dungeon` (beim Sieg in `RunScene`), `has_won`, `is_dungeon_open`, `meets({dungeon, level})`. Neues Spiel = nur der erste Dungeon offen. Dungeon-Brett: gesperrte Dungeons grau mit „Gesperrt: erst … schaffen.“, „Betreten“ aus; geschaffte mit „Schon einmal geschafft!“.
- **Materialien bei Egon:** `shop.json` `materials` (Kupfer, Bronze ab Stufe 3, Eisen nach der Glut, Silber nach dem Moor, Gold nach Frost). `ShopGoods.roll` würfelt erst das Material (`open_materials`, alte Materialien × `old_material_mult`), dann das Teil (`pool`); Ware = `gear.json` `<material>_<teil>` (40 Teile). Der Hebel kostet × `lever_mult` des besten offenen Materials. Tooltip des Chancen-Balkens: Material-Chancen und was als Nächstes öffnet.
- **Ausrüstung neu verteilt:** Waffe und Handschuhe = Schaden, Helm/Brust/Beine = Schild-Herzen, Stiefel = Tempo (Werte je Material, `docs/BALANCE.md`).
- **Fallen** (`scenes/objects/hazard.gd`, `Hazard`): `floors.json` `hazard_types` (lava, poison, spikes, ice_spikes: damage, size, cycle, color, glow); Gebiete/Ebenen `hazards` [[Art, [min, max]]]. `Dungeon._add_hazards` legt sie in normale Räume (eigener Zufall, Tür-Wege ±1,4 m, Mitte und Steine frei), `_check_hazards` trifft den Spieler über `Player.take_hit` (danach die übliche Unverwundbarkeit). Stacheln fahren im Takt `cycle` [unten, oben] aus, kurz vorher wackeln sie.
- **Neue Gegner:** 65 (davon 22 Bosse) aus den Smithy-Bildern, mit eigener Stimme und Beute; 23 neue Beute-Sorten (Werte steigen je Dungeon).
- **Größere Dose** (Skill, Gruppe „Laden“): `MetaState.box_limit` = `meta.json` Limit + `Skills.bonus("box_limit")`.
- **Stufen** `growth` 1,25; Seltenheiten R4/R5/R7 ab Stufe 16/21/28; Skill-Preise nach Stufe gestaffelt.

## Tränke und Trank-Platz – 2026-11-27, `feature/wiese-traenke`

- **Daten:** `data/potions.json` (`unlock_deaths` 2, `slots` 1, `table_chance`, `tour_potion`, `potions`: Heiltrank heilt 2 Herzen, Großer Heiltrank 3 Herzen nach der Glut). Ein Trank ist `{id, potion: true}` (+ `price` auf dem Tisch, + `count` im Inventar).
- **Tode zählen:** `MetaState.add_death` (in `RunScene._on_died`, Flucht zählt nicht), `deaths`. Nach dem 2. Tod ist `MetaState.potion_tour_due`: beim nächsten Laden-Besuch macht Egon seine **Trank-Vorführung** (`EgonScenes.run_potion_tour`): kurz besorgt, er zieht den Hebel (gratis, kein Zug des Tages, `MetaState.lay_potion_table` / `ShopGoods.potion_table`), der Heiltrank leuchtet, er kauft ihn (gratis), er fliegt ins Inventar, dann in den Trank-Platz. Danach `MetaState.unlock_potions`: Tränke kommen auf den Tisch (`ShopGoods.pick_potion`, Chance `table_chance`).
- **Trank-Platz:** in der Helden-Ansicht unten links neben den Füßen (`HeroPanel`, „Trank“, erst nach der Vorführung sichtbar; eine eigene Reihe unter den Relikten hätte den Hauptmenü-Knopf verdeckt). `MetaState.potion_slot_names`, `slot_of` (Trank → erster freier Trank-Platz), `equip`/`unequip` wie bei Ausrüstung; Egon kauft Tränke für 30 % zurück. **Direkt kaufen** (2026-11-29, `feature/trank-kaufen-ziehen`): einen Trank vom Tisch auf einen Trank-Platz ziehen = bezahlt und angelegt (`MetaState.buy_and_wear`, im Laden `_hero_judge`/`_hero_drop`); ein Trank, der dort lag, geht an den ersten freien Lager-Platz (kein Platz = nichts passiert). Test: `test_potion_drag_buy`. Stapelbare Beute (Bomben, Münzen, Erz; `loot.json` `stack` > 1) zeigt im Inventar und Lager immer ihre Zahl, auch bei 1.
- **Im Dungeon:** `RunState.use_gear` nimmt die Tränke mit (`RunState.potions`), **Q** (`Controls.POTION`, in den Einstellungen änderbar) ruft `Player._drink_potion` → `RunState.drink_potion` (heilt, nimmt den Trank auch zu Hause vom Helden: `MetaState.use_potion`). Bei vollem Leben oder ohne Trank passiert nichts (HUD-Meldung). Das HUD zeigt unter Bomben/Schlüsseln das Trank-Bild und die Taste.

## Wispernde Wiese, neue Gegner-Muster – 2026-11-27, `feature/wiese-traenke`

- **Dungeon `wiese`** (nach dem Moor, wie der Frostgipfel; Leben ×2,5): Gebiete Hohes Gras, Kristallwiese, Jagdgrund (`floors_wiese`). Ebene 6 hat immer den Wildhüter als Boss (Ebene 3/4 nehmen Kristallkoloss und Spinnenmutter vorweg).
- **Hohes Gras** (`scenes/run/meadow.gd`, `Meadow.add_grass`): je Raum ein `MultiMeshInstance3D` aus vielen gekreuzten 2D-Büscheln (Bild im Code), `floors.json` `grass` {height, per_m2, color, spread}. Kleine Gegner (Grasotter 0,8 m) und Fallen verschwinden darin. Nicht im Startraum (Steuerungs-Text).
- **Neue Fallen:** `snare` (Fangeisen, versteckt), `snare_thrown` (vom Boss geworfen, sichtbar), `hidden_spikes`. `Hazard.holds()` / `spring(player)`: schnappt einmal zu, halber Herz Schaden, `Player.hold(sek)` (kein Laufen, kein Dash; Schießen geht), dann weg. `hidden`: kaum sichtbarer Fleck. `DungeonTraps.add_hazard(kind, at, life)` für geworfene Fallen.
- **Neue Gegner-Arten** (`scenes/actors/enemy_moves.gd`, `EnemyMoves`), jede mit Vorwarnung (Wackeln, Anschwellen, Ziel-Linie):
  - `charger` (Grasotter): läuft auf den Raum-Achsen; steht der Spieler in seiner Reihe/Spalte, wackelt er und stürmt geradeaus bis zur Wand, dann kurz betäubt. Mit `laser` (Funkelstein): Strahl statt Ansturm. Schutz: schräg zu ihm stehen.
  - `turret` (Kreuzkrabbe hüpft, Riedwächter steht fest und wird nicht geschubst): schießt sein `pattern`.
  - `wall` (Wandspinne): klettert an den Wänden (`climb` m hoch), berührt nie, schießt Dreifach-Schuss.
  - `bouncer` (Knallkäfer): fliegt schräg, prallt ab, explodiert beim Tod (`death_blast`, trifft auch den Spieler).
  - `spawner` (Wespenbär): flieht, lässt Wespen frei (schwillt vorher an), platzt beim Tod in Wespen (`death_spawn`).
  - `shell` (Kristallbrocken): im Panzer unverwundbar (Treffer prallen ab), öffnet sich kurz, schießt, nur dann verwundbar.
  - Dazu: `revive` (Strohmann fällt erst um, liegend nochmal treffen), `death_spawn` (Teilschleim → 2 Schleimchen), `death_shots` (Distelkrähe), `burrow.shots` (Wühlmaus schießt beim Auftauchen), `pattern` für Schützen (Wilderer: Dreifach-Schuss), `tint` (ein Bild, mehrere Gegner).
- **Schussmuster** (`Enemy.shoot_pattern`): aimed, fan3, cross (+), diagonal (x), star, alternate (+ dann x), ring.
- **Laser** (`scenes/actors/enemy_beam.gd`, `EnemyBeam`, `Enemy.fire_beam`): erst dünne blinkende Warn-Linie (blinkt kurz vor dem Schuss schneller), dann dicker Strahl bis zur Wand; `sweep` dreht ihn, `track` lässt die Linie dem Spieler folgen (Bogen spannen), `fire` 0 = nur die Linie.
- **Bosse** (`BossBrain`): `keep_distance` (umkreist den Spieler auf Abstand), `stationary`, Trait `evade` (springt zur Seite, wenn ein Schuss kommt; nicht beim Spannen; Spieler-Schüsse in Gruppe `Projectile.GROUP`). Neue Angriffe: `aimed_shot` (Bogen spannen mit Ziel-Linie, dann schneller Pfeil, 1 Herz), `snares` (3 Fangeisen im Dreieck um den Spieler, Lücken dazwischen), `volley` (3 Pfeile, wütend 5), `laser`, `laser_sweep` (hinter dem Boss ist sicher), `cross` (+ dann x). Hängt der Spieler in einem Fangeisen, spannt der Wildhüter sofort (kurz) – Rüstung/Schild-Herzen fangen den Treffer ab.
- **Pfeile:** `EnemyShot.arrow` (Stab mit Spitze in 3D), `damage`.
- **Gleiche Steuerung und Tastenhilfe** (2026-11-28, `feature/steuerung-tastenhilfe`): Shift+Klick schiebt im Laden ein Lager-Teil ins Inventar (`MetaState.stash_to_bag_anywhere`), im Tab ein Teil zwischen Tasche und sicherem Platz (`BagBoard.shift_clicked` → `BagWindow.shift_move`). Überall gleich: R/Rechtsklick beim Ziehen dreht, Shift+Klick schiebt. Tastenhilfe: eine Zeile unten im Laden (zwischen Hauptmenü und den rechten Knöpfen) und der Hinweis im Tab; Einstellung „Tastenhilfe anzeigen“ (`settings.cfg` `ui`/`key_help`, `BagWindow.key_help_on`). „Sortieren“ steht jetzt rechts neben dem Lager über „Kein Platz“. Test: `test_same_controls`.
- **Ausrüstungs-Sets** (2026-11-28, `feature/ausruestungs-sets`): 3 Knöpfe „Set 1–3“ unter der Helden-Figur (nur im Reiter Ausrüstung). Rechtsklick speichert die getragene Ausrüstung (nur Ausrüstungsplätze, keine Relikte/Tränke; Teil = `id|rarity|type`, `StashComfort.save_gear_set`, gespeichert unter `gear_sets`), Klick legt das Set an (`wear_gear_set`: passende Teile aus dem Lager über `equip`, das Getragene geht ins Lager). Leeres Set: Egon sagt, wie man speichert. Test: `test_gear_sets`.
- **Rückkauf** (2026-11-28, `feature/rueckkauf`): Jeder Verkauf an Egon (Lager `MetaState.sell`, Inventar `sell_from_bag`) wird gemerkt (`sold_today`, neueste zuerst, höchstens `BUY_BACK_PLACES` = 3, ohne Platz/Sperre). Unter dem Quest-Platz „Zurückkaufen“ mit 3 Plätzen (Preis = Verkaufspreis); Klick → `StashComfort.buy_back` (Gold aus der Dose, Teil ins Lager, sonst daneben), Egon sagt `barks.bought_back`. Neuer Tag (Run-Ende, Admin) leert die Liste. Test: `test_buy_back`.
- **Kann ich mir leisten / besser** (2026-11-28, `feature/laden-leisten`): Egons Tisch (`ItemBoard.gold_limit` = Dose): zu teure Ware abgedunkelt, Preis rot. Ausrüstung, die besser ist als das Getragene im selben Platz (oder der Platz ist leer), bekommt oben rechts einen grünen Pfeil (`Shop.better_pieces`, `ShopGoods.better_than_worn`: Summe der Werte `gear_score`, Faktoren `_mult` zählen mit ihrer Änderung; Waffen anderer Klassen nie). Test: `test_table_marks`.
- **Laden-Komfort** (2026-11-28, `feature/laden-komfort`): **Sperren** mit Strg+Klick auf ein Lager-Teil (`ItemBoard.lock_clicked` → `StashComfort.toggle_lock`, Feld `locked`, kleines Schloss im Bild): wird nicht verkauft (`MetaState.sell`), bleibt beim Sortieren liegen. **Sortieren** (Knopf unter dem Lager oder T; Rechtsklick auf den Knopf wechselt Art/Seltenheit/Wert, `StashComfort.sort_mode`): `StashComfort.sort_stash` legt alle nicht gesperrten Teile neu von oben links (Art: Ausrüstung, Relikte, Tränke, Behälter, Rucksäcke, Beute; große Teile zuerst). **Tooltip** im Lager: „Egon zahlt: N Gold“ bzw. „Gesperrt …“ (`ItemBoard.show_sell_value`). **Bereit-Check** vor dem Run (`Shop.readiness_warning`): leerer Trank-Platz (wenn Tränke offen), Relikt mit nur noch 1 Run, Inventar ≥ 80 % voll → Egon sagt es einmal, der nächste Klick startet. Hebel-Preis stand schon am Hebel. Test: `test_shop_comfort`.
- **Mehr Laden-Komfort** (2026-11-30, `feature/laden-komfort-3`): **Alle Beute verkaufen** (Knopf unter „Sortieren“, `Shop.sell_all_loot`): erster Klick → Egon nennt Teile und Gold (`barks.sell_all_ask`), Knopf zeigt „Sicher? N Gold“; zweiter Klick → `StashComfort.sell_all_loot` verkauft aus Lager und Inventar alles, was `sells_with_all` erlaubt (Beute mit Wert; nicht gesperrt, keine Bomben, Schlüssel, `use`-Teile, Quest-Steine, nicht Egons Rubin); jede andere Änderung im Laden fragt neu. **Vergleich** im Tooltip (`ShopGoods.compare_with_worn`, `ShopSlot.compare_lines`): „Gegen Getragenes:“ und je geänderten Wert „▲/▼ Name alt → neu“ (`fire_delay_mult`: weniger ist besser); `ShopSlot.tooltip_control` färbt ▲ grün, ▼ rot (`_make_custom_tooltip` in `ShopSlot` und `ItemBoard`). **Heute verdient** (`MetaState.end_run` → `day_earned` {gold, days}: Gold nach Hause + Wert der Beute, die neu ist (Beute aus dem Inventar zu Hause zählt nicht doppelt); `take_day_earned` holt es einmal): `Shop.show_day_earned` zeigt es über Egon (`shop.json` `day_earned.show_seconds`), ab `greedy_from` Gold leuchtet Egon golden, hüpft und sagt `barks.earned`; nach mehreren Tagen ohne Besuch „Seit deinem letzten Besuch“. Test: `test_shop_comfort_more`.
- **Tab-Komfort** (2026-11-28, `feature/tab-komfort`): Tab hält das Spiel schon an (keine eigene Einstellung nötig). Neu im `BagWindow`: „Wert der Tasche: N Gold“ unter dem sicheren Platz (`Bag.total_value`, aktualisiert nach Ziehen, Verkaufen, Wegwerfen), **Schnell-Wegwerfen**: Maus über Beute, X halten (`DROP_HOLD` 0,45 s, Balken im Infotext) → `Dungeon.drop_from_bag`; Ausrüstung/Relikte/Tränke nicht. Werte enden mit „Reichweite: N m“ (seit 2026-11-29, vorher Synergien). Infotext 6 statt 7 Zeilen (Fenster bleibt gleich groß). Test: `test_bag_comfort_play`.
- **Egon an seinen Orten** (2026-11-28, `feature/egon-umzug`): `quests.json` `locations` `egon` {tint, gimmick} (Moor: Mücken kreisen um den Kopf, ab und zu Klatsch; Wiese: Niesen mit Hüpfer; Frostgipfel: bläulich, zittert, Zähneklappern; Glutschlund: rötlich, Schweißtropfen). `story.json` `place_lines` (`<ort>_arrive`, `<ort>_lever_N`, Texte aus `docs/figuren/EGON_EHRLICH.md`): nach dem Umzug (`Shop._move_shop`) sagt Egon den Ankunftsspruch, beim Hebel mit `PLACE_LINE_CHANCE` (35 %) einen Ortsspruch statt „Frische Ware!“. `Shop._apply_place_look`, `_process` (Gimmick, Töne per SoundSynth). Test: `test_egon_places`.
- **Sturmadler** (2026-11-28, `feature/vogel-boss`): Boss `storm_eagle` am Sturmgipfel (Bild Berg-Falke, groß). `sky_meteors`: fliegt hoch (`set_jump` bis `SKY_HEIGHT`, unverwundbar, Schatten-Markierung folgt), wirft `meteors` (+2 ab Phase 2) Meteoriten (`BossThrows.drop_meteor`: roter Kreis, fallender Feuerball, Explosion, Treffer in 1,1 m auch für Fliegende, Glutreste `hazard_types` `embers` für `ember_life` s); in Phase 3 im Ring um den Spieler; landet wieder. `dive`: kreischt, markiert die Stelle des Spielers, stürzt darauf (Schaden in 1,3 m), liegt 1,4 s betäubt (`stun_left`, doppelter Schaden). `gust`: Wackeln + Wind-Ton, dann Stoß (`Player.knock`, `gust` m/s). Dazu Federhagel (`spray`), Helfer (`summon` Berg-Falke), `phase_attacks` [ring, sky_meteors]. Test: `test_storm_eagle_play`.
- **Säurewurm** (2026-11-28, `feature/wurm-boss`): Boss `acid_worm` im Tiefen Moor (Bild Sumpfschlange, grünlich, groß). Trait `underground`: zwischen den Angriffen unter dem Boden (`hidden_phase`, Staubhügel `Fx` „dust“ zeigt, wo er ist). `worm_dive`: unter dem Boden zum Spieler, rote Markierung, wo der Spieler stand (`MARK_TIME`), Grollen, dann Sprung im hohen Bogen (`Enemy.set_jump`, `DIVE_HEIGHT`) auf die Stelle (in der Luft treffbar), Landung: Wackeln, Staub, Schaden in 1,6 m. `acid_spit`: taucht auf (wackelt), spuckt `spit` (+2 in Phase 2+) Säure-Klumpen im Bogen (`BossThrows.lob_acid`: Markierung, grüne Kugel, beim Landen Treffer in 0,9 m und Säurepfütze `hazard_types` `acid` für `acid_life` s; Fliegen schützt). `phase_attacks` für die Phasen. Test: `test_acid_worm_play`.
- **Wandgeist** (2026-11-28, `feature/wand-geist`): Gegner `wall_wraith` (Totengruft), ai `wall_ghost` in `EnemyMoves` (stellt sich selbst hin wie `wall`). Zustände: versteckt (`hidden_phase`, unverwundbar, `hide` s) → Vorwarnung an einer Wandstelle außerhalb der Türen (`emerge` s: roter Fleck, Geister-Puff, Heulen per SoundSynth, Wackeln) → draußen (`out` s): zieht den Spieler an (`Player.pull_towards`, `pull` m/s, wirkt nur in diesem Bild; Gegenlaufen geht langsamer, Fliegen und Fangeisen heben es auf), Saug-Ton wird lauter/höher je näher, Schwaden zwischen Spieler und Geist → im Umkreis `reach`: Ausholen (`claw_windup`, Kratz-Ton, Wackeln), dann Kralle (`damage`) → zurück in die Wand; auch nach Ablauf von `out` oder nach einem Treffer. Test: `test_wall_ghost_play`.
- **Boss-Phasen** (2026-11-28, `feature/boss-phasen`): `enemies.json` `boss_phases` (für alle Bosse): `at` [0,5, 0,25] → Phase 2 und 3 (`BossBrain.phase`, `angry()` = Phase ≥ 2). Wechsel (`_enter_phase`): laufender Angriff endet, `transition` Sekunden Brüllen (`Enemy.roar`: Wackeln, tiefe Stimme, Grollen, Bildschirm wackelt), in der Zeit unverwundbar (Treffer klirren) und kein Angriff; neue Farbe (`tint` je Phase, `Enemy.set_phase_tint` auf die eigene Tönung); Phase 2 bringt einen neuen Angriff (eigene `phase_attacks` des Bosses oder der erste aus `extra_attacks`, den er noch nicht hat). Pause zwischen Angriffen × `pause` je Phase, Schüsse × `shot_speed` je Phase (Phase 3 = Wut); Vorwarnungen bleiben gleich lang. Musik je Phase schneller und höher (`boss_phases` `music` [1,0, 1,04, 1,08], `AudioManager.set_music_intensity`, neue Musik setzt zurück). Boss-Balken mit weißen Strichen an den Phasen-Grenzen (`Hud._show_phase_marks`, nicht beim Anführer). Test: `test_boss_phases_play`.
- **Monster-Falle** (2026-11-28, `feature/monster-falle`): `floors.json` `ceiling_traps` (chance je normalem Raum, Ebene: `ceiling_trap_chance`, ab `from_floor`, nicht Stein-Kammer/direkt am Start). Versteckte `PressurePlate` (`hidden`, `ambush`; `DungeonTraps.add_ceiling_trap`), nur der Spieler (nicht fliegend) löst aus, nur einmal (`spent`). Dann: Platte sichtbar, Klick, Grollen von oben (`ceiling_rumble`), „Eine Falle!“, Staub (`Fx` „dust“) und rote Schatten (`Fx.marker`) an `count` Landeplätzen um den Spieler (`spread`); nach 70 % von `warn` fällt das Bild des Gegners von der Decke (`_falling_picture`), bei `warn` landen echte Gegner der Ebene (Aufprall `ceiling_drop`, Staub, Wackeln), Türen zu (`_start_fight`). Timer pausieren mit dem Spiel; nach jedem Warten wird geprüft, ob der Spieler noch im Raum lebt. Test: `test_ceiling_trap_play`.
- **Stachelsteine** (2026-11-28, `feature/stachelsteine`): `floors.json` `spike_stones` (chance je Raum, Ebene: `spike_stone_chance`, ab `from_floor`, nicht in Stein-Kammern/direkt am Start), `scenes/objects/spike_stone.gd` (`SpikeStone`): Stein-Bild mit 8 Eisenstacheln, dreht sich, fährt auf festen Bahnen (`line_x`/`line_z` hin und her, `square`/`circle` als Runde; `DungeonTraps.add_spike_stone`). Berührung: `damage` (Unverwundbarkeit begrenzt) und Rückstoß (`Player.knock`, `push`); fliegende Spieler sicher; keine Kollision (Schüsse fliegen durch, nicht zerstörbar). Rumpeln alle 0,55 s als 3D-Ton (`spike_rumble`), Funken an jedem Wendepunkt. Nur im Raum des Spielers (`_tick_spike_stones`). Test: `test_spike_stones_play`.
- **Pfeil-Wände** (2026-11-28, `feature/pfeil-waende`): `floors.json` `arrow_traps` (chance je normalem Raum, Ebene kann `arrow_trap_chance` setzen, ab `from_floor`, nicht direkt am Start). `scenes/objects/arrow_trap.gd` (`ArrowTrap`): Loch in der Wand (dunkles Viereck auf Schusshöhe 0,8 m), vor jedem Schuss `warn` Sekunden Vorwarnung (glüht rot, wackelt, Klick-Ton per SoundSynth aus dem Loch), dann Pfeil (`EnemyShot` `arrow`, `damage`, Zisch-Ton). Arten: `timed` (1–2 Löcher in einer Seitenwand, eigener Takt), `row` (4 Löcher an Nord-/Südwand nacheinander, `gap`), `plate` (2 Löcher + `PressurePlate` in einer Bahn: Spieler oder laufender Gegner drauf → Klick, Platte sinkt, Löcher schießen; `cooldown`). Pfeile mit `EnemyShot.enemy_damage` treffen auch Gegner (der erste in der Bahn). Nur der Raum des Spielers tickt (`DungeonTraps._tick_arrow_traps`); fliegende Spieler und Gegner lösen Platten nicht aus. Test: `test_arrow_traps_play`.
- **Kisten und Stein-Kammer** (2026-11-28, `feature/kisten`): `data/chests.json`, `scenes/objects/chest.gd` (`Chest`, StaticBody3D auf `LAYER_ROCKS`). Arten: Holzkiste (`wood`: F öffnet, Bombe zerbricht sie, Inhalt fällt heraus), Schlosskiste (`lock`: Schlüssel oder Bombe; Bombe = `bomb_loss` Dinge weniger), Tresorkiste (`vault`: nur Schlüssel, Bombe prallt ab mit Klong, Runen-Lichthof flackert). Jeder Schlüssel öffnet jede Kiste (`RunState.use_key`). **Öffnen mit F** (seit 2026-11-30, `feature/f-oeffnen`): Kisten und Schlüssel-Türen gehen nicht mehr beim Anlaufen auf. `DungeonChests.near_closed_chest` (`Chest.REACH`), `near_locked_door` (`DOOR_TOUCH`), `interact_kind` (Hinweis „[F] Kiste öffnen“/„Tür aufschließen“ unten im HUD, gleiches Feld wie „Mit dem Händler handeln“), `interact` (Taste `Controls.TALK` in `RunScene._unhandled_input`, Händler hat Vorrang; ohne Schlüssel „Du brauchst einen Schlüssel“). Normale Gitter-Türen gehen nach dem Kampf weiter von selbst auf, `DungeonChests.open_chest(room, chest, how)`: `drops` Dinge im Kreis um die Kiste aus `table` (coins/heart/bomb/key), `item_chance` = Item-Sockel (Pool item). Kisten-Beute zählt **nicht** zum Raum-Budget (kostet Schlüssel/Bombe). `Dungeon.explode` trifft Kisten im Radius + halbe Kistenbreite. **Stein-Kammer** (`room.chamber_chance`, nicht im Raum direkt am Start): Kiste in der Mitte, 1–2 Steinringe (`ring_radius` 2,2/3,4, `ring_rocks` 12/18), dann keine anderen Steine; `DungeonRoom.chamber_radius` hält Gegner-Spawns, Fallen und Lose-Kisten fern. **Lose Kisten** (`loose_chance`) an freien Plätzen ohne Steine/Fallen. Geschlossene Kisten auf der Karte (`Chest.map_icon`, über `room.loot`). Töne `chest_open`, `chest_unlock`, `chest_break`, `chest_clank` (`audio.json`). Test: `test_chests_play`.
- **Geister werden unsichtbar** (2026-11-28, `feature/geister-unsichtbar`): `invisible` {every [min, max], duration, hit_reveal, whisper} bei Geist, Moorgeist, Gruftgespenst. Wach und nicht eingefroren verblasst der Gegner alle `every` Sekunden für `duration` Sekunden (`Enemy.invisible`, `is_unseen()`): Bild fast weg (leichtes Flimmern), kein Ring/Keil, kein Punkt auf der Karte (`Minimap`), Zielhilfe und suchende Schüsse überspringen ihn (`Dungeon.nearest_enemy`). Er bewegt sich weiter und ist treffbar; ein Treffer zeigt ihn `hit_reveal` Sekunden. Unsichtbar keine Berührung, keine Schüsse (`shoot_from`), keine Rufe, dafür alle ~1 s ein Flüstern (`whisper`, SoundSynth, 3D). `INVISIBLE_SHIMMER` (0,5 s) vor dem Auftauchen schimmert er; Verschwinden/Auftauchen mit Wusch-Ton (`boss_teleport`) und blassem Puff (`Fx` „ghost_puff“). Liegt er (revive) oder schläft er, ist er sichtbar. Test: `test_ghosts_play`.
- **Untote stehen wieder auf** (2026-11-28, `feature/untote`): `revive` {time, times, down_life, stand_life}; `times` 0 = jedes Mal (Skelett, Zombie, Fluchskelett, Ghul, Skelettritter, Moorleiche). Bei 0 Leben fällt der Gegner um (liegt flach, dunkler, `down_life` Leben), unter ihm wächst ein blassgrüner Lichthof (`Enemy._rise_glow`); `RISE_WARNING` (0,8 s) vorher zuckt er und stöhnt (eigene Stimme tief + `wake`-Ruf), dann steht er mit `stand_life` (0,5) des vollen Lebens auf. Leiche nochmal treffen = endgültig tot (erst dann Beute/EXP, der Raum bleibt bis dahin zu). Tod durch den Boss-Tod (`_forced`) zählt sofort. Test: `test_undead_play`.
- **Schuss-Farben nach Schaden** (2026-11-28, `feature/schuss-farben`): `enemies.json` `shot_colors.steps` (damage in halben Kohlen, color, core, size, pitch, flicker, trail). `EnemyShot.look_for(damage)` nimmt die Stufe mit dem größten `damage` ≤ Schaden: ½ grün, 1 rot, 1½ violett (flackert), 2 schwarz mit weißem Kern (Rauchschweif), ab 2½ gold (flackert, Funken). Kugel (`EnemyShot.ball_for`, `Fx.colored_ball`), Lichthof und Licht (`glow_color`: bei sehr dunklen Schüssen der Kern), Pfeil-Spitze, Laser (`Enemy.fire_beam`: `EnemyShot.color_for`, `color` nur als gewollte Ausnahme) und Ton (`pitch_for`: schwerer = tiefer) kommen daraus. Test: `test_shot_colors_play`.
- Tests: `test_meadow_play.gd` (Gras, jedes Muster einmal), `test_potions.gd` (Regeln, Vorführung im echten Laden, Trinken im echten Dungeon).

## Tauben auf Fallen, eigene Fallen, Vulkandrache – 2026-11-27

- **Tauben** (`floors.json` `hazard_types` `decor`: sprite `world_props/city_7_walk.png`, 6 Bilder, fps, height, count, return): `Hazard._build_decor` stellt sie auf sichtbare Fallen (nie auf `hidden`), sie picken; `Hazard.scare()` (von `DungeonTraps.check_hazards`, wenn der Spieler getroffen wird) lässt sie hoch und weg fliegen, nach `return` Sekunden landen sie wieder.
- **Eigene Fallen** (Logik fertig, noch kein Item): `hazard_types` mit `owner: "player"` (Krähenfüße `player_spikes`, Glutfleck `player_fire`, eigenes Fangeisen `player_snare`). `Hazard.from_player`, `touch_enemy` (Schaden `damage_mult` × Schuss-Schaden, je Gegner höchstens alle `every` s, Fangeisen betäubt `hold` s über `stun_left`; fliegende und eingegrabene Gegner nicht), `hurts_at` trifft nie den Spieler bei eigenen Fallen. Item-/Relikt-Feld `traps` [{kind, chance}] → `ShotStats.traps` (`RunState.compute_stats`) → `Projectile._end` → `DungeonTraps.shot_ended` würfelt und ruft `place_player_trap` (höchstens `PLAYER_TRAPS_MAX` 6 je Raum, die älteste geht, verschwindet nach `life`).
- **Große Gegner-Bilder:** `enemies.json` `frame` [Breite, Höhe] (Standard 48 × 48), `attack_sheets` {Angriff: Endung} → `Enemy.show_attack` / `end_attack` (von `BossBrain._start` / `_finish`).
- **Boss-Arena:** `enemies.json` `arena` {light, hazards} → `Dungeon._build_arena` nach der Boss-Wahl (eigener Zufall; `_place_hazards` wie bei normalen Räumen, Tür-Wege und Mitte frei).
- **Vulkandrache** (`volcano_dragon`): 128 × 96, 4,4 m, Leben 240, Feuer (spray/spiral/ring, Bild `breath`), Schwanzhieb (charge, Bild `tail`), ruft Lavahunde; Arena mit 4–5 Lava-Feldern und rotem Licht; fester Boss von `floors_vulkan` Ebene 6.
- Tests: `test_traps_play.gd` (Tauben, eigene Fallen, Schuss legt Falle, Höchstzahl), `test_new_dungeons_play.gd` (Drache, Arena), `test_dungeons.gd` (Daten eigener Fallen und Tauben).

## Boss-Halle mit dem Altar der Neun (BossHall) – 2026-11-27

- **Dateien:** `scenes/run/boss_hall.gd` (`BossHall`, erbt von `DungeonRoom`), `scenes/run/dungeon.gd` (Abschnitt „Boss hall“), Daten `data/boss_hall.json`, Musik `boss_rock` (`assets/audio/music/boss_rock_01.wav`, erzeugt von `assets/_reference/music/make_boss_rock.py`)
- Der Boss-Raum des Rasters ist jetzt eine **Vorhalle** ohne Kampf: in der Mitte steht ein offenes Tor (zur Eingangstür gedreht). Hineinlaufen → `Dungeon.enter_boss_hall`: die Halle wird beim ersten Mal gebaut, weit weg vom Raster (`HALL_CELL`, wie der Testraum), `size` Räume groß (2 × 2 = 29 × 21 m), dunkler (`ambient_dark`), düstere Musik (`music_altar`), das Tor hinter dem Spieler ist zu.
- In der Mitte der Altar (Smithy-Amboss), rundherum 9 Säulen auf einer Ellipse, Rillen im Boden vom Altar zu jeder Säule. Der Boss-Raum-Teil aus `enemies.json` `arena` (Licht, Lava) kommt in die Halle (`_build_arena(hall)`).
- **Szene** (näher als `wake_distance` an den Altar): Steuerung aus, HUD aus, schwarze Balken, Blick zum Altar → die 9 heiligen Kristalle fliegen von oben herein (eigenes Licht in ihrer Farbe) → kreisen immer schneller über dem Altar → blitzen auf und fallen schnell hinein → der Altar leuchtet → Energie fließt durch die Rillen (`beam_<element>.png`), jede Säule leuchtet auf (`pillar_<element>.png`, Element schwebt oben) → Stille (`silence`) → der Boss fällt von oben (`boss_drop`) mit Schatten → Landung: Schlag, `Dungeon.start_boss_fight`, Rock-Musik (`music_fight`), HUD zurück, der Lebensbalken füllt sich (`BossHall.WAKE_TIME`), so lange steht der Boss still → Kampf.
- Wartezeiten laufen über `create_timer(t, false)` (Pause hält die Szene an); `skip_intro()` springt ans Ende (Admin-Menü, Tests).
- Nach dem Boss: Halle hell, Tor offen (`exit_open`), Falltür, Boss-Item und Herz zwischen Altar und Tor (`_boss_rewards(room, base)`). Durchs Tor zurück in die Vorhalle (dort ggf. der Sonderraum).
- Raum-Grenzen laufen jetzt über `Dungeon.room_rect` / `rect_of` / `room_size` (Gegner, Spieler, Fallen, Beute, Karte), weil die Halle größer ist als ein Raum.

## Admin-Menü (AdminMenu, nur im Editor) – 2026-11-27

- **Dateien:** `scenes/ui/menus/admin_menu.gd` (im Code gebaut), `scenes/run/run.gd`, `Game.travel`, `MetaState.give_piece`
- **P** (nur `OS.is_debug_build()`) öffnet es statt des Testraums; das Spiel hält an, P/Esc schließt.
- **Reise:** Dungeon + Ebene wählen → „Hinreisen“ (gleicher Run, Ebene neu gebaut); darunter in Gruppen (2026-12-04, `feature/admin-gruppen`): **Endboss-Räume** (gold: Boss-Altar, Räderkluft, Drachenhort, Szenen überspringen; Tooltip nennt die Dungeons, die dort enden, aus `dungeons.json` `end_room`, und ihren Endboss), **Räume dieser Ebene** (Boss-Raum = Ebenen-Boss, Start, Item, Shop, Geheim, Opfer, Sonderraum), **Fallen und Mysterium**, **Test** (alle Items auf Sockeln).
- **Items:** alle Items mit Suche, Doppelklick gibt eins, „Alle Items ablegen“.
- **Ausrüstung:** Ausrüstung (mit Seltenheit), Relikte, Tränke – Doppelklick legt an (bleibt im Spielstand, der Run nutzt es sofort); angelegte Teile anklicken = ablegen (ins Inventar zu Hause).
- **Cheats:** Leben voll, Unverwundbar, Raum leeren, +5 Bomben/Schlüssel, +1000 Gold in die Dose, +1 Spielerstufe, Dungeon als geschafft markieren.
- **Bosse** (2026-12-01, `feature/admin-bosse`, `scenes/ui/menus/admin_boss_page.gd`): alle Bosse (`enemies.json` `ai: boss`) als Bild-Felder wie im Lexikon (Tooltip: Name, Dungeon, Ebene, Raum). Klick = Kampf: `AdminBossPage.home_of` sucht die Heimat (Endboss eines Dungeons → letzte Ebene, End-Halle; sonst erste Ebene, deren `bosses` ihn nennen → Boss-Raum), setzt `Dungeon.admin_boss` (statisch, übersteht den Szenenwechsel) und reist mit `Game.travel` hin; `Dungeon.build` nimmt diesen Boss statt des zufälligen und springt danach (`_go_to_boss`) in den Boss-Raum bzw. Boss-Altar / Räderkluft / Drachenhort. Oben [◀ Letzter] [Selber] [Nächster ▶]: der Boss davor / derselbe / der nächste in der Liste (`AdminBossPage.current` merkt den letzten). Seit 2026-12-04 nach Dungeon gruppiert (`AdminBossPage.groups_of_bosses`): Überschrift Dungeon, dann „ENDBOSS“ mit Goldrahmen, dann „Boss-Räume“ nach Ebene; Bosse ohne Ebene unter „Ohne festen Ort“. Test: `test_admin_bosses_play`.
- Texte nur deutsch (Entwickler-Werkzeug, absichtlich ohne Übersetzung).

## AK-47 (Gewehr-Modus, nur Admin) – 2026-12-01, `feature/ak47`

- **Dateien:** `data/items.json` `ak47` (alle Regeln im Feld `rifle`), `scenes/actors/rifle.gd` (`Rifle`, Kind von `Weapon`), `scripts/systems/cs_movement.gd` (`CsMovement`), `scenes/actors/player.gd` (`_rifle_move`, `set_view_punch`), `Enemy.ray_hit`, `Hud.ammo_label`, Test `test_ak47_play`.
- `"admin_only": true`: in keinem Pool (`Content.pool`), nicht im Lexikon; nur über Admin → Items.
- `"mode": "rifle"` geht allen Modi vor (`RunState.compute_stats` → `ShotStats.MODE_RIFLE`, `ShotStats.rifle`). Dann gelten nur die `rifle`-Werte: keine Feuerbälle, kein Glutmond/Helfer, kein Dash, `move_speed` egal.
- **Laufen wie CS2** (`CsMovement`, Zahlen in CS-Einheiten, `unit` = 0,0254 m): am Boden Reibung (`friction`, `stop_speed`), dann Beschleunigen (`accelerate` × `max_speed`, 215 = 5,5 m/s) nur in Wunschrichtung → Gegentaste bremst mit voller Kraft (Counter-Strafe); in der Luft Schwerkraft 800, Sprung 302, Luft-Beschleunigung bis `air_max_wishspeed` 30 (Air-Strafe); Stamina nach Sprung/Landung. Leertaste springt, Strg duckt (34 %, Sicht tiefer), Shift geht (52 %). Boden ist Höhe 0, auf Steinen kann man stehen; `Player.is_hit_by` misst ab den Füßen.
- **Schießen** (`Rifle`): 650 rpm, 30 Schuss, R (oder Abdrücken bei leerem Magazin) lädt in 1,8 s nach (Balken im HUD, Töne `reload_out`/`reload_in`/`bolt`). Jede Kugel ist ein Strahl (Hitscan): erste Wand/Stein/Kiste oder erster Gegner (`Enemy.ray_hit`, aufrechter Zylinder). Kopf = oberste 30 % der Höhe und innen 75 % des Radius → ×3 Schaden, eigener „Ding“-Ton.
- **Genauigkeit wie CS2** (Tausendstel Radiant): `stand` 4,81 / `crouch`, + `move` × (Tempo über 34 % bis 95 % der Höchstgeschwindigkeit), + `jump` in der Luft, + `fire` je Schuss (klingt in `recovery_time` auf ein Zehntel ab), + fester `spread`. Rückstoß-Muster `recoil` (Grad rechts/hoch je Kugel), die Kamera zeigt `view_punch` (50 %) davon; das Ziel (`Player.aim_direction`) bleibt, wo die Maus es hinlegt.
- Alle Töne mit `SoundSynth` aus den `sounds` des Items (Schuss, leer, Nachladen, Kopftreffer, Sprung, Landung).

## Fliegen (Flags fly, ghost) – 2026-11-28

- **Dateien:** `scenes/actors/player.gd` (`flying`, `_update_flight`), `scenes/run/dungeon.gd` (`_check_hazards`), `scenes/run/gear_chasm.gd` (`tick`), `data/items.json`, `data/player.json` `fly_height`/`fly_bob`
- `fly` oder `ghost`: Fallen am Boden (Gift, Stacheln, Lava, Fangeisen) wirken nicht auf den Spieler, in der Räderkluft fällt er nicht, die Sicht schwebt `fly_height` höher und leicht auf und ab. `ghost` nimmt zusätzlich die Stein-Ebene aus der Kollision des Spielers (geht durch Steine). Schüsse treffen den Flieger wie vorher.

## Räderkluft (GearChasm) – 2026-11-28

- **Dateien:** `scenes/run/gear_chasm.gd`, `data/gear_chasm.json`, `scenes/run/dungeon.gd` (`CHASM_CELL`, `chasm`, `enter_gear_chasm`, `in_gear_chasm`), Admin-Menü Knopf „Räderkluft“, Test `test_gear_chasm_play.gd`
- Boss-Halle über einem Abgrund, weit weg vom Ebenen-Raster (wie der Boss-Altar). Boden nur auf Plattformen: feste Mitte (Boss-Podest = Hindernis), vier feste Tür-Plattformen an den Wänden (Ankunft: Süden), innerer Ring 4 Plattformen gegen den Uhrzeigersinn, äußerer Ring 4 Plattformen im Uhrzeigersinn. Die Schienen sind Rechtecke (`GearChasm.path_point`), beide Ringe brauchen `period` Sekunden je Runde → alle `period`/4 Sekunden ist von jeder Tür ein Weg bis zur Mitte offen (Tür, außen, innen, Mitte). Der erste Weg öffnet `wait_at_start` Sekunden nach dem Betreten.
- Der Spieler hat keine Schwerkraft; `GearChasm.tick` (aus `Dungeon._physics_process`) prüft, ob unter ihm eine Plattform ist (bis `reach` über den Rand), verschiebt ihn mit der Plattform und lässt ihn sonst fallen: Steuerung aus, nach unten, `fall_damage` halbe Herzen, zurück an die letzte Stelle auf festem Boden. `on_leave` bricht einen Fall ab (Admin-Teleport, Testraum).
- **Endboss-Halle:** `dungeons.json` `end_room: "gear_chasm"` (Moor) → das Portal der letzten Ebene führt hierher statt zum Boss-Altar. Der Endboss erscheint auf dem Podest, `Enemy.pinned` (läuft nicht, `tick` hält ihn fest). Das Podest blockt nur den Spieler (Ebene 16, `DAIS_LAYER`), Schüsse gehen durch. Helfer fahren mit ihrer Plattform mit und können nur dort hinüber, wo Plattformen sich berühren. Danach: Podest frei, goldenes Licht, Boss-Item und Herz auf der Mitte, Quest-Stein wie im Boss-Altar (`Dungeon.in_end_hall`).
- Bomben und Blinzeln bleiben nur im Hallen-Rechteck.

## Egons Rubin-Auftrag, Seil und Portal (Rope, Portal, BossAltar) – 2026-11-27

- **Dateien:** `scenes/objects/rope.gd`, `scenes/objects/portal.gd`, `scenes/run/boss_altar.gd`, `scenes/run/dungeon.gd`, `scenes/run/run.gd`, `MetaState.rope_due/ruby_due/deliver_ruby`, `data/meta.json` `ruby_quest`, `data/achievements.json`
- Erster Boss (Spielstand neu, Ebene `ruby_quest.floor`): lässt sicher den Rubin fallen. **Nur wenn der Boss im Boss-Raum besiegt wurde** (`Dungeon._boss_beaten`), fällt zusätzlich ein Seil vom Himmel (`ROPE_SPOT`, neben der Mitte). Falltür nach unten und Boss-Item kommen wie immer.
- Am Seil: hinaufklettern, Tag zu Ende, alles kommt mit, Erfolg `first_boss`, End-Bildschirm „Hinausgeklettert!“. Danach nie mehr ein Seil (`rope_done`).
- Egon nimmt den Rubin im Laden (`ruby_due`: nach dem Seil oder sobald ein Rubin im Inventar ist), einmal.
- Letzte Ebene: nach dem Boss steigt ein Portal statt der Falltür auf → Boss-Altar mit dem End-Boss (`dungeons.json` `end_boss`) → goldenes Licht (Sieg).

## Händler im Dungeon mit F (Handelsfenster) – 2026-11-27

- **Dateien:** `scenes/run/dungeon.gd` (`keeper`, `near_merchant`, `trading`, `merchant_relic`, `buy_relic`), `scenes/ui/hud/bag_window.gd` (`open(trade)`), `scenes/ui/hud/hud.gd` (`talk_prompt`), `scripts/core/controls.gd` (`TALK` = F, änderbar), `data/floors.json` `shop`
- Steht man im Shop-Raum näher als `talk_distance` am Händler, zeigt das HUD „[F] Mit dem Händler handeln“. F öffnet das Inventar als Handelsfenster: nur dort kauft er Beute (Rechtsklick). Tab im Shop-Raum verkauft nichts mehr.
- Oben im Handelsfenster bietet er ein **Relikt** an (ein schon gefundenes Item, `ShopGoods.pick_relic`, Preis = Stufen-Preis × `relic_price_mult` × Shop-Faktor), bezahlt mit dem Gold aus der Tasche. Gekauft liegt es sofort zu Hause im Inventar (`MetaState.give_piece`) und bleibt auch beim Tod.
- Übersetzungs-Skript liest jetzt auch `message.emit("…")` und `show_message("…")`.

## Relikt-Skills, blaues Herz – 2026-11-27

- `data/skills.json`: **Zähigkeit** (Schild-/Eisenherzen) entfernt; an ihrer Stelle **Blaues Herz** (eine Stufe, Effekt `blue_hearts`: ein blaues Herz zu Beginn jedes Runs, `RunState.use_skills`).
- **Reliktschutz** (4 Stufen, Effekt `relic_keep_tier`): Relikte bis zu dieser Stufe gehen nie kaputt (`ShopGoods.relic_forever`, geprüft in `MetaState._wear_relic`, auch für schon gekaufte Relikte). Dafür hält Stufe 1 jetzt 5 Dungeons (`relics.json`).

## Skill-Baum: jede Stufe ein eigenes Feld – 2026-11-27

- `scenes/shop/skill_tree.gd`: Jede Stufe eines Skills ist ein eigener Knopf (`Skill_<id>_<stufe>`), Stufe 1 an `pos`, die weiteren direkt darunter. Eine Stufe geht erst auf, wenn die darüber gelernt ist (`SkillTree.level_problem`: „Erst die Stufe davor lernen“). Unter jedem Feld der Preis dieser Stufe (`G` Gold, `P` Skillpunkte) oder ✓. Ketten (`requires`) laufen seitlich (L-Linie von Stufe 1 zu Stufe 1).
- `Skills.gold_at / points_at / min_level_at` = Kosten einer bestimmten Stufe.

## Skill-Baum in zwei Seiten, langsameres Leveln – 2026-11-27

- **Links** (Spalten < 0, wachsen nach links): Skills, die nur Skillpunkte kosten (Kampf, Überleben mit Blaues Herz → Dicke Haut). **Rechts** (Spalten > 0, wachsen nach rechts): Skills, die nur Gold kosten (Rucksack, Relikte, Laden; Goldnase hängt an Reliktpflege). Trennstrich in Spalte 0, große Seiten-Überschriften (`groups` mit `big`).
- `data/levels.json` `exp_table` [64, 90] + `base_exp` 30: Anfang langsamer, ab etwa Stufe 5 dieselbe Kurve wie vorher.

## Maus-Empfindlichkeit wie CS2 – 2026-11-27

- `Game.get_mouse_sensitivity` / `set_mouse_sensitivity` (0,01–20, Standard 2,5, gespeichert als `controls/mouse_sensitivity_cs2`), `Game.look_radians_per_count` = Empfindlichkeit × 0,022° (CS2 `m_yaw`/`m_pitch`) je Zählschritt der Maus, links/rechts und hoch/runter gleich (`Player.look`, mit `screen_relative`, also ohne Skalierung des Fensters).
- Einstellungen → Steuerung: Schieber (0,1–10) und rechts ein Zahlenfeld (auch mit Komma). Gleiche Zahl wie in CS2 = gleicher Weg pro Zentimeter (gleiche Maus-DPI vorausgesetzt; Windows-Mausbeschleunigung „Zeigerbeschleunigung verbessern“ sollte aus sein).
- Keine DPI-Einstellung im Spiel (2026-12-02 entschieden): die DPI stellt man an der Maus ein, im Spiel nur die Sens. Damit gilt automatisch cm/360° = 360 × 2,54 / (DPI × Sens × 0,022) wie in CS2.

## Seitenverhältnis (gestreckt wie in CS2) – 2026-12-02

- Einstellungen → Grafik → „Seitenverhältnis“: Wie Bildschirm (Standard), 16:9, 16:10, 4:3, 5:4 gestreckt (`DisplaySettings.ASPECTS`, gespeichert `display/aspect`).
- Die 3D-Welt wird 360 px hoch und so breit wie das Verhältnis gezeichnet (4:3 = 480 × 360) und dann seitlich über den ganzen Bildschirm gestreckt (`DisplaySettings.view_fit`, `RunScene.fit_view`: Größe und `scale` des `SubViewportContainer` „View“). Sichtfeld bleibt senkrecht gleich, also sieht man bei 4:3 seitlich weniger, alles wirkt breiter. Der HUD wird genauso gestreckt (alle Anzeigen liegen in `HUD/Screen`, `Hud.fit_screen`; im Code gebaute Anzeigen kommen mit `screen.add_child` dorthin). Inventar (Tab), Pause-Menü und End-Bildschirm bleiben ungestreckt.
- Ändert sich das Fenster oder die Einstellung (`Game.aspect_changed`), passt sich die Ansicht sofort an.
- Einstellungs-Seiten scrollen jetzt in fester Höhe (`PAGE_SIZE` 320 × 240), damit jeder Reiter auf den Bildschirm passt (Steuerung war 435 px hoch).

## Fadenkreuz wie CS2 (Crosshair) – 2026-11-27

- `scenes/ui/hud/crosshair.gd` (`class_name Crosshair`): Stil (Kreuz / nur Punkt / aus), Farbe (die fünf CS2-Farben oder eigene), Deckkraft 0–255, Länge, Dicke, Abstand (auch negativ), Punkt in der Mitte, Umriss + Dicke, T-Form. Größen in Pixeln bei 1080p. Gespeichert in `user://settings.cfg` Abschnitt `crosshair`; `Crosshair.set_value` sendet `Game.crosshair_changed`, HUD und Vorschau zeichnen neu.
- Einstellungen: neuer Reiter „Fadenkreuz“ mit Vorschau und „Standard wiederherstellen“ (= das alte Aussehen).

## Blickrichtung der Gegner – 2026-11-27

- Unter jedem Gegner liegt neben dem Ring ein gefülltes Viertel (`Fx.facing_wedge`, 90°-Keil, Farbe `Enemy.WEDGE_COLOR`), gedreht nach `Enemy.look_direction()`: wohin er läuft (dreht mit `LOOK_TURN_SPEED`), im Stand zum Spieler; Schildträger (`front_guard`, `guard`) zeigen ihre Schild-Seite (`_facing`). Unsichtbar mit dem Ring (unter der Erde, an der Wand).

## 3D-Ton der Gegner – 2026-11-27

- Vorher war kein Ton räumlich (alles `AudioStreamPlayer`, mittig). Jetzt: `AudioManager.play_sound_at(id, ort, parent)` / `play_stream_at(...)` legen einen kurzlebigen `AudioStreamPlayer3D` an den Ort (in `Dungeon.effects`), gehört von der Kamera der SubViewport (`audio_listener_enable_3d`). `data/audio.json` `spatial`: `unit_size`, `max_distance`, `panning_strength`, `voices` (höchstens so viele gleichzeitig, der älteste hört auf).
- Alle Gegner-Töne laufen über `Enemy.sound(id, pitch)` (Treffer, Tod, Rufe, Schüsse, Ansturm, Graben, Laser, Explosion, Boss-Töne) und kommen aus ihrer Richtung; die manuelle Abschwächung der Rufe (`CRY_FALLOFF_DB`) ist weg. Musik und Spieler-/Menü-Töne bleiben ohne Richtung.

## Dungeon-Brett nur offene Dungeons, Gegner im Lexikon – 2026-11-27

- `DungeonBoard`: nur Dungeons mit `MetaState.is_dungeon_open` (`open_dungeons()`), dazu der Hinweis, dass der Sieg den nächsten öffnet. Rechts unter der Beschreibung die Gegner des Dungeons (`Content.dungeon_enemies`: Gegner, Start-Gegner und Bosse aller Ebenen, End-Boss) als kleine Bilder (`Content.enemy_icon`: erstes Bild des Sheets), unbekannte als schwarze Silhouette.
- `Progress.meet_enemy / has_met / met_enemies` (`user://progress.cfg` `enemies`): beim ersten Kill eines Gegners (`Dungeon._on_enemy_died`).
- `LexiconWindow`: Reiter „Items“ (wie vorher) und „Gegner“ (nach Smithy): Gegner nach Dungeon gruppiert, besiegte mit Bild, Leben, Schaden, Tempo, Boss, Beute (`loot.json` mit Chance) und Fundort; sonst Silhouette und „???“.
- Seit 2026-11-30 (`feature/brett-gegner-lexikon`): Die Gegner-Bilder auf dem Brett sind Knöpfe; ein Klick öffnet das Lexikon über dem Brett (`DungeonBoard.open_lexicon`, Fenster wird beim ersten Klick neben dem Brett angelegt) beim Gegner-Reiter mit dessen Seite (`LexiconWindow.point_at_enemy`, wie die Lexikon-Links in Smithy): Feld eingerahmt und ins Bild gescrollt, ein noch nicht besiegter Gegner wackelt rot („???“). Esc schließt erst das Lexikon, dann das Brett; geht das Brett zu, geht das Lexikon mit.
- Seit 2026-12-02 (`feature/lexikon-leben`): Das Lexikon zeigt „Grund-Leben“ (`enemies.json` `hp`) und darunter je Dungeon, in dem der Gegner vorkommt, „Leben in <Dungeon>: 5.4–8.4“ (`LexiconWindow.enemy_hp_lines`, `Content.enemy_hp_range`: `hp` × `hp_mult` der Ebene × `hp_mult` des Dungeons, niedrigste bis höchste Ebene mit diesem Gegner, End-Boss auf der letzten; Anführer ×4 nicht mitgezählt). Rechnung wie `Enemy.setup`. Im Dungeon selbst gibt es kein Lexikon.

## Mehr Rückmeldung in der Oberfläche („Juice“) – 2026-11-27

- **Schadenszahlen** (`Fx.damage_number`, über `Dungeon.on_enemy_damaged` aus `Enemy.take_damage`): Zahl ploppt über dem Gegner auf, steigt und verblasst; starker Treffer (≥ 1,6 × eigener Schaden) groß und gold, Kill orange-rot. Immer lesbar (`no_depth_test`, feste Größe).
- **Treffer-Marker** am Fadenkreuz (`Crosshair.show_hit`, Signal `Dungeon.enemy_damaged`): kurzes weißes X, rot beim Kill.
- **Konfetti** beim Tod eines Gegners (`Fx.confetti`, Boss mehr).
- **Beute-Popups** rechts im HUD: „+2 Rattenfell“ in der Seltenheitsfarbe (`RunState.loot_picked`, aus `Pickup`).
- **Wenig Leben** (≤ 1 Herz): roter Rand pulsiert wie ein Herzschlag, die Herzen schlagen mit (`Hud._refresh_low_life`).
- **Knöpfe** (`scripts/core/ui_juice.gd`, von `Game` an jeden neuen Knopf gehängt): wachsen unter der Maus, federn beim Drücken.
- **End-Bildschirm:** EXP-Balken füllt sich animiert; jede neue Stufe: „Stufe X!“ springt auf, Konfetti, Ton.

## In der Luft – 2026-11-28 (`feature/luft`)

- `RoomAir.add_air` (`scenes/run/room_air.gd`), aufgerufen von `Dungeon` nach der Deko: ein `CPUParticles3D` „Air“ je Raum, Kasten über den ganzen Raum bis zur Wandhöhe, mit `preprocess` schon gefüllt, jedes Teilchen blendet ein und aus (`color_ramp`).
- Daten: Thema `air` = Id aus `air_types` in `data/floors.json` (`color` mit Deckkraft, `amount`, `size`, `glow`, `gravity`, `speed`, `damping`, `lifetime`). `glow` = weicher Punkt (`Fx.soft_dot`), additiv, ohne Nebel; sonst ein kleines Quadrat.
- Fester Seed je Raum, ändert den Zufall des Dungeons nicht. Test: `test_room_air_play`.

## Deko in den Räumen – 2026-11-28 (`feature/deko`)

- `RoomProps.add_props` (`scenes/run/room_props.gd`), aufgerufen von `Dungeon` direkt nach `RoomBuilder.build_shell`: legt im Raum einen Knoten `Props` an und stellt 2–5 aufrechte Bilder (Billboard, dreht sich nur um die Hochachse, schattiert wie Steine) an die Wände. Nur Aussehen: keine Kollision, nicht auf der Karte, nicht aufhebbar.
- Daten: Thema `props` in `data/floors.json` = [[Bild, Gewicht, Höhe in Metern], …]; oben `props` = `count` [min, max], `min_gap` (Abstand untereinander), `inset` [min, max] (Abstand zur Wand). Türöffnungen bleiben ±1,9 m frei.
- Eigener Zufall je Raum (`hash([Ebene, Zelle, "props"])`), damit Gegner, Steine und Beute denselben Zufall behalten wie vorher. Test: `test_room_props_play`.
- **Zerbrechliche Deko** (2026-11-28, `feature/kaputte-deko`): Bilder aus `props.break.textures` (Bild -> Ton) werden ein `BreakableProp` (`scenes/objects/breakable_prop.gd`, StaticBody3D auf `LAYER_ROCKS`, Zylinder so hoch wie das Bild): blockiert Laufen und Schüsse wie ein kleiner Stein. Kaputt machen ihn Feuerbälle/Pfeile (`Projectile._move`, der Schuss endet dort), der Schwertschwung (`FireSlash._blocked`, geht weiter) und Bomben/Explosionen (`Dungeon.explode`). `Dungeon.break_prop`: Splitter (`Fx.shards`: Bild in 2×2 Teile, fliegen auseinander), Ton im Raum, mit `coin_chance` (+ Glück) Münzen `coins` [min, max]; die zählen zum Raum-Budget (`loot.json` `room_budget`), eine Kiste gibt also nie mehr her, als der Raum erlaubt. Der Raum kennt seine Kisten (`DungeonRoom.breakables`).

## Tag und Nacht (Regel der Wiese) – 2026-11-28 (`feature/wiese-nacht`)

- Ebene `night: true` (Wiese: Ebene 2, 4, 6): `Content.floor_data` → `_make_night` mit `floors.json` `night`: Licht der Räume mal `light_mult` und `tint` (dunkler, blauer), `air` (Glühwürmchen) statt der Luft des Themas, statt `enemies` die `night_enemies` des Themas. Tagsüber schweben auf der Wiese Sporen.
- `Dungeon._darken_sky`: eigene Kopie des WorldEnvironment, Umgebungslicht mal `ambient_mult` und `ambient_tint` (die Szene selbst bleibt unverändert, der nächste Tag ist wieder hell). HUD-Banner: „Gebiet · Nacht“. Test: `test_night_play`.

## Erdbeben (Regel des Glutschlunds) – 2026-11-28 (`feature/erdbeben`)

- `Quake` (`scenes/run/quake.gd`, Kind `Quake` des Dungeons in Themen mit `quake: true`): nur im Kampf (`is_fighting`), nie in den Hallen der Endbosse, alle `every` [min, max] Sekunden `shake()`: Sicht wackelt (`Player.shake`), Grollen (`voice`), Meldung „Die Erde bebt!“, `stones` Steine. Der erste landet neben dem Spieler, die anderen irgendwo im Raum.
- Je Stein wächst ein dunkler Schatten (`warn` Sekunden), der Stein (`stone`) fällt im letzten Moment, `land()`: Staub, Ton `rock_fall`, `damage` halbe Herzen für den Spieler im Schatten (nicht beim Fliegen), `enemy_damage` für Gegner (nicht für Bosse). Alles läuft als eine Tween-Kette am Schatten (kein `await`). Test: `test_quake_play`.

## Glatteis und Eiswände (Regel des Frostgipfels) – 2026-11-28 (`feature/frost-eis`)

- **Glatteis:** Falle `ice_floor` mit `slide` (Griff 0..1) tut nie weh (`Hazard.slides`, `hurts_at` = false), glänzt. `Player._physics_process` nimmt die Beschleunigung mal `Dungeon.floor_grip(pos)`: auf Glatteis dauert Anlaufen und Bremsen lange, man rutscht. Wer fliegt, rutscht nicht. In der Eishöhle 1–2, am Sturmgipfel 0–1 je Raum.
- **Eiswände:** Thema `rock_melt` (Eishöhle, Sturmgipfel: 3) macht Steine zu Eis (`Rock.melt_hits`, Bild `ice_pillar_2`), öfter als Wand (`rock_patterns` walls). Feuerbälle (`Projectile._move`, nicht Pfeile/Brot/Sterne) und der Feuerhieb (`FireSlash._blocked`) rufen `Dungeon.melt_rock`: der Stein wird kleiner und durchsichtig (Ton `ice_hit`), nach dem letzten Treffer ist er weg (`ice_melt`). Bomben sprengen ihn wie jeden Stein. Test: `test_frost_play`.

## Irrlichter (Regel des Moors) – 2026-11-28 (`feature/irrlichter`)

- `WispLure` (`scenes/objects/wisp_lure.gd`): `Dungeon._add_wisp` stellt in normale Räume von Themen mit `wisps: true` (Sumpfufer, Tiefes Moor) mit `chance` ein grünes Licht (Kugel, Lichthof, Licht, schwebt). Erst wenn der Raum geschafft ist und der Spieler näher als `lure_distance` kommt, fliegt es zur nächsten von `spots` Stellen (Ton `voice`). An der letzten ruft es `Dungeon.wisp_reached`: Schatz (`treasure_chance`: Münzen `coins` + `per_floor`, außerhalb des Raum-Budgets) oder Hinterhalt (Türen zu, Gegner `ambush`).
- Eigener Zufall je Raum (`hash([Seed, Ebene, Zelle, "wisp"])`). Daten: `floors.json` `wisps`. Test: `test_wisps_play`.

## Wirkungs-Chance und stille Räume – 2026-11-29 (`feature/effekt-chance`)

- **Wirkungen auf Gegner nur per Chance:** `player.json` `effects.status_flags` (burn, slow, poison, freeze, fear, bleed, daze). Jedes Item mit so einer Wirkung (als `flags` oder `chance`) gibt `status_chance` 10 % je Schuss (`ShotStats.apply_flags`); gleiche Wirkung von zwei Items stapelt (19 %), Glück +`luck_chance` 4 % je Punkt. Andere Chancen (z. B. Ausweichen) bleiben wie im Item. Item-Texte zeigen „Wirkung: 10 % je Schuss, mehr mit Glück“ (`ShotStats.status_text`). Test: `test_status_chance`.
- **Stille Räume** (`floors.json` `quiet_rooms`, `Dungeon._rolls_quiet_room`): 14 % der normalen Räume ab Ebene 2 (nicht neben dem Start, nicht im Tutorial) haben keine Gegner: „traps“ (Boden-Fallen der Ebene doppelt, sonst Stacheln/versteckte Stacheln; 60 % Pfeil-Wände; 1–2 Stachelsteine) oder „empty“ (ganz leer). Kein Anführer, kein Mysterium dort (`DungeonRoom.quiet`). Test: `test_quiet_rooms_play`.

## Laden, Tausch, Rucksäcke, Freischalt-Fenster – 2026-11-29 (`feature/laden-tausch-rucksack`)

- **Boss-Phasenwechsel** 0,7 s statt 1,4 s (`enemies.json` `boss_phases.transition`).
- **Tränke auf dem Tisch:** jeder Hebel-Zug legt den Heiltrank (`always_potion`, 25 Gold) hin, mit 30 % (`table_chance`) dazu einen starken (Großer Heiltrank ab Start, Schutztrank ab Moor-Sieg).
- **Hebel-Glück setzt zurück:** `MetaState.lucky_pulls` zählt Züge ohne R2-oder-besser-Ausrüstung; davon hängt der Bonus ab (`ShopGoods.rarity_weights`, 5 % je Zug). Kommt ein R2+, beginnt er wieder bei 0 (neuer Tag ebenso). Der Preis hängt weiter an `pulls_today`.
- **Tausch:** je Dungeon zwei Lager-Reihen (alte Spielstände mit 1 Reihe je Tausch wachsen beim Laden nach, `MetaState._grow_old_stash_rows`) (`trades.json` `lager_reihe_*`, `get.stash_rows`, einmalig, mit Beute dieses Dungeons, `unlock.open` = Dungeon offen); dazu Großer Heiltrank, Schutztrank, Fluchtseil (Moor), Eisenschlüssel (Glutschlund), Kräutertasche, Eisen-, Silber-, Karawanen-Rucksack. Lager über 4 Reihen scrollt (`Shop._stash_scroll`). `MetaState.meets` kennt `open`.
- **Rucksäcke:** Die Skills geben keine Rucksäcke mehr. Skill **Rucksack-Platz** (`rucksack`, 2 Stufen, 250/1500 Gold, 2. Stufe ab Moor): je ein Rucksack mehr anbaubar, höchstens `meta.json` `bag.backpack_max` 3. Rucksäcke kommen von Egons Tisch und aus dem Tausch.
- **Freischalt-Fenster** (`scenes/ui/menus/unlock_popup.gd`, `UnlockPopup`): neues Item als Silhouette auf heller Platte mit Name und Text, Erfolg mit farbigem Pokal; mehrere nacheinander („Nächstes“). Im Dungeon nur bei offenem Tab (`Run._show_unlocks_in_bag`), sonst nur Melodie (`achievement`) und das Fenster wartet (`UnlockPopup.pending`, auch bis in den Laden); Tab zu = es wartet wieder. Im Laden sofort (nicht während Egons Touren). Ersetzt die Banner und die Laden-Meldung oben. Test: `test_unlock_popup`.

## Schlüsseltasche im Dungeon – 2026-12-02 (`ccr-fd52d737-e94rc1`)

- Schlüsseltasche jetzt 1 × 2 groß mit 3 Plätzen innen (Raster 1 × 3, je ein Schlüssel) und `portable: true` (`containers.json`): sie darf ins Inventar und in den sicheren Platz (`Bag.is_piece`/`is_known` nehmen tragbare Behälter, `ShopGoods.is_portable`).
- Im Run: `Bag.add` legt Schlüssel zuerst in die Tasche (`ShopGoods.box_add_loot`), `Bag.count_of` zählt den Inhalt mit (Schlüssel-Anzeige, Aufheben-Filter), `Bag.remove` nimmt zuletzt aus der Tasche (Türen: `RunState.use_key`, zerbrechliche zuerst). Tod: im Inventar ist die Tasche mit Inhalt weg, im sicheren Platz bleibt sie. Beim Heimkommen zerbrechen zerbrechliche Schlüssel auch in der Tasche (`MetaState.end_run`). Test: `test_containers_trades`.

## Rechtsklick-Menü im Laden – 2026-12-02 (`ccr-fd52d737-e94rc1`)

- Rechtsklick auf ein Teil im Lager, Inventar oder sicheren Platz öffnet `ItemMenu` (`scenes/shop/item_menu.gd`) an der Maus: **Untersuchen** (`ItemInfoWindow`: Bild im Seltenheitsrahmen, Text aus `ShopSlot.describe`, was Egon zahlt, wer es fallen lässt mit Chance (`loot.json` enemies, unbekannte Gegner „???“), wofür Egon es tauscht (`trades.json` give), ob gesperrt), **Sperren/Entsperren** (Lager `StashComfort.toggle_lock`, Inventar `MetaState.toggle_bag_lock`; `Bag.put_place` behält „locked“), **Drehen** (`MetaState.turn_in_stash` / `turn_in_bag`, aus bei quadratischen Teilen), unten rot **Wegwerfen** (zweiter Klick „Wirklich wegwerfen?“, `MetaState.discard` / `discard_from_bag`; nicht für Quest-Steine, Egons Rubin und volle Behälter: `can_discard`). Klick daneben oder Escape schließt.
- **Strg + Rechtsklick** verkauft sofort (`ItemBoard.sell_clicked`, `BackpackBoard.sell_clicked`); ein einfacher Rechtsklick verkauft nicht mehr. Gesperrtes wird auch aus dem Inventar nicht verkauft. Test: `test_item_menu`.

## Aus dem Behälter ins Inventar – 2026-12-02 (`feature/behaelter-ins-inventar`)

- Teile aus einem offenen Behälter lassen sich direkt ins Inventar und in den sicheren Platz ziehen (`StashContainers.container_fits_bag` / `container_to_bag`, `BackpackBoard.dragged_loot` nimmt `"from": "container"`). Shift fragt „Wie viele?“ wie überall (`StackSplit`).
- Gemeinsame Regel `MetaState.put_into_bag(bag, piece, cell, rot)` für Lager → Inventar und Behälter → Inventar: Beute auf gleiche Beute legt so viele drauf, wie der Stapel noch nimmt (Bomben bis 5), auf freie Felder höchstens einen Stapel; der Rest bleibt, wo er war. Ausrüstung, Relikte, Tränke auf freie Felder. Neu dabei: auch aus dem Lager stapelt Beute jetzt auf einen Inventar-Stapel (vorher nur auf freie Felder).
- Ziehen innerhalb des Inventars zeigt grün auch beim Stapeln und Tauschen (Vorschau probiert `Bag.move_to` an einer Kopie; `MetaState.bag_fits` entfällt). Test: `test_container_to_bag`.

## Behälter mit Raster, Schlüsseltasche – 2026-12-02 (`ccr-fd52d737-e94rc1`)

- Behälter (`containers.json`) haben statt `slots` ein Raster `grid` = [Breite, Höhe] wie Lager und Inventar: jedes Teil deckt seine Felder (`ShopGoods.piece_size`), liegt mit `x`, `y`, `rot` im Behälter (`StashContainers.container_items` legt alte Listen einmal aus, `ItemGrid.settle`). Rucksäcke im Lager haben ihre eigene Form als Raster. `container_put(uid, index, cell, rot)` (auf ein Feld oder irgendwo, gleiche Beute stapelt bis `stack`), `container_move` (innen verschieben/stapeln), `container_take` (ein Stück zurück ins Lager). `ShopGoods.container_grid`, `cells_used`; Tooltip „Belegt: Felder/Felder“.
- `ContainerWindow` zeigt den Behälter als `ItemBoard` (ziehen hinein/heraus/innen, R dreht, Strg+Klick = ein Stück zurück ins Lager), steht rechts neben dem Lager und immer ganz auf dem Bildschirm (`Shop._place_container_window`). `ItemBoard.drag_extra` trägt die uid mit.
- **Schlüsseltasche** (`schluesseltasche`): 1 × 2 im Lager, Raster 2 × 3, Art `key` (neu: `ShopGoods.kind_of` gibt Schlüsseln die Art „key“, Materialbehälter nehmen keine Schlüssel mehr), Schlüssel stapeln bis 3; Tausch bei Egon (2 Sumpfhaut + 1 Moorkern), sobald das Moor (zweiter Dungeon) offen ist. Test: `test_containers_trades`, angepasst `test_home_bag`, `test_backpack_shop`.

## Lager: Icons oben rechts, mitwachsendes Raster – 2026-12-02 (`ccr-fd52d737-e94rc1`)

- Sortieren und Alles verkaufen sind kleine Icon-Knöpfe rechts neben dem Titel „Lager“ (`Shop._icon_button`, Bilder `assets/ui/kit/icon_sort.png`, `icon_sell.png` aus `make_ui_kit.py`); der Text steht im Tooltip (Sortierung, „Sicher? N Gold“). Nach dem ersten Klick auf Alles verkaufen leuchtet das Icon rot-gold, der zweite verkauft.
- „Kein Platz“ steht jetzt unter dem Raster und nur, wenn dort etwas liegt (`_overflow_column`).
- Ein durch Tausch breiteres Lager (bis 10 × 14) bekommt kleinere Felder (`STASH_ROOM_W`), es sind 5 Reihen sichtbar (`STASH_VISIBLE_ROWS`), mehr scrollt.

## Laden: Egons Sprechblase, aufgeräumtes Layout – 2026-12-02 (`ccr-fd52d737-e94rc1`)

- `scenes/story/speech_bubble.gd` (`SpeechBubble`, erbt von `DialogBox`): Egon spricht im Laden in einer Blase mit Spitze zu seinem Mund (kein Porträt), X oder Klick auf die Blase schließt sie; eine einzelne Bemerkung (`bark`) verschwindet nach `shop.json` `bubble.seconds` + `per_letter` je Buchstabe von selbst; `speak` (Egons Führung) wartet weiter auf den Klick. Die Blase wächst von ihrer Ecke `anchor` nach oben und links.
- Layout (`shop.gd` Konstanten `MERCHANT_AT`, `MONEY_BOX_AT`, `STASH_Y`, `LEVER_SCALE`): das feste Sprechfenster zwischen Tisch und Lager ist weg, das Lager rückt nach oben (zeigt bis zu 6 Reihen), Egon steht unten rechts (Blase links von ihm über der Knopfleiste), die Dose unter dem Quest-Platz, der Hebel etwas kleiner mit Preis direkt darunter, über dem Tisch der Titel „Egons Tisch“ (Tooltip erklärt Kaufen/Verkaufen), die lange Erklärung im Reiter Inventar ist jetzt Tooltip am Titel. Test: `test_speech_bubble`.

## Laden: schnell verschieben, Alles einlagern – 2026-12-02 (`ccr-fd52d737-e94rc1`)

- **Strg + Linksklick** verschiebt sofort: im Lager (`ItemBoard.quick_clicked` → `Shop.quick_to_bag`, `MetaState.stash_to_bag_anywhere`) ins Inventar, im Inventar und im sicheren Platz (`BackpackBoard.quick_clicked`, `_safe_board.quick_clicked` → `Shop.quick_to_stash`, `MetaState.bag_to_stash`) ins Lager. Shift+Klick im Lager geht weiter. Kein Platz: Ton „denied“, Egon sagt `no_room`.
- **Sperren** jetzt mit **Alt + Linksklick** (`ItemBoard.lock_clicked`; vorher Strg), Hinweise und Tooltips angepasst.
- **Alles einlagern** (Knopf neben dem sicheren Platz im Reiter Inventar, `Shop.store_all` → `MetaState.store_all(with_safe)`): alles aus dem Inventar ins Lager; der sichere Platz nur mit Haken „auch sicherer Platz“ (gemerkt in `settings.cfg` Abschnitt `shop`, `store_safe`). Was nicht passt, bleibt. Test: `test_shop_quick_move`.

## Händler im Shop-Raum, Gold-Grenze im sicheren Platz – 2026-11-30 (`ccr-fd52d737-e94rc1`)

- `floors.json` `shop.keeper_chance` (0,5): nur in jedem zweiten Shop-Raum steht ein Händler, sonst ist der Stand leer (Meldung beim Betreten). `shop.kinds` (Gewicht, Bild): **Krämer** `items` (ein Item und Vorräte auf Sockeln, wie vorher; nicht ansprechbar), **Reliktehändler** `relics` (`count` = 3 verschiedene Relikte aus schon gefundenen Items, `Dungeon.merchant_relics`; ohne gefundene Items kommt der Ankäufer), **Ankäufer** `buyer` (kauft Beute, Rechtsklick im Handelsfenster). Würfel eigener Zufall je Ebene (`hash(seed, floor, "merchant")`). Seit 2026-11-30: leerer Stand höchstens auf einer Ebene je Run (`shop.max_empty_shops` 1), Reliktehändler auch nur auf einer (`kinds.relics.max_per_run` 1), danach Krämer oder Ankäufer; gemerkt in `RunState.shop_floors` (`shop_floor_open` / `note_shop_floor`; ein vom Admin/Test bestellter Händler zählt nicht). `Dungeon.open_shop(kind)` stellt einen bestimmten Händler hin (Tests, Admin).
- `Dungeon.sell_from_bag` nur beim Ankäufer (`merchant_buys`), `near_merchant` nur bei Reliktehändler und Ankäufer, `buy_relic(index)`. `BagWindow`: Handelsfenster zeigt die Relikte als Liste (je Zeile Bild im Seltenheitsrahmen, Name, Haltbarkeit, Text, „Kaufen: N Gold“).
- **Gold im sicheren Platz** höchstens so viel wie in die Dose passt (`Bag.safe_gold_limit` = `MetaState.box_limit`: 200, mehr mit dem Skill Größere Dose). `Bag.add` (Aufheben), `put_at`, `move_to` (Ziehen, Stapeln, Tauschen, Shift+Klick) halten sich daran: was nicht passt, bleibt in der Tasche bzw. auf dem Boden (beim Ziehen eines großen Stapels geht nur der erlaubte Teil hinein; Gold aus der Dose ebenso: `MetaState.box_to_bag` legt über `Bag.fit_on` so viel ab, wie passt, der Rest bleibt in der Dose). Das Inventar sagt es („Im sicheren Platz höchstens 200 Gold …“, auch als Tooltip am sicheren Platz). Test: `test_shop_room_play`, angepasst `test_flee_play`, `test_bag_meta`.

## UI-Kit: edlere Fenster – 2026-11-30 (`ccr-fd52d737-e94rc1`)

- Eigene Pixel-Grafik `assets/ui/kit/*.png` (Fensterrahmen in dunklem Walnuss mit Bronze-Gold-Kante und Goldnieten, vertiefte Flächen, Felder, Messing-Knöpfe normal/hover/gedrückt/aus/an, Tooltip, rote Titelplakette, Balken, Scrollbalken, Trennlinie). Erzeugt von `assets/_reference/ui_kit/make_ui_kit.py` (Farben in `PALETTE`, Ränder in `MARGINS`; nach Änderungen neu laufen lassen und importieren).
- `assets/ui/theme.tres` nutzt das Kit: Button/OptionButton, Panel/PanelContainer (Fenster), `HudPanel`, neu `InsetPanel`, `ItemSlot`, `TitleBar`, Tooltip, ProgressBar, HSlider, Scrollbalken, Trennlinien, Häkchen-Knöpfe (goldener Knopf statt grün).
- `scripts/core/ui_style.gd` (`UiStyle`): dieselben Bilder für Fenster im Code (`panel`, `panel_light`, `inset`, `slot`, `slot_padded`, `slot_safe`, `button_on`, `plate`, `divider_line`, `title`, `framed(Farbe)` für Ladenplätze in Seltenheitsfarbe), `draw_cell` (Raster-Felder) und `draw_piece` (Teile im Raster: dunkle Kontur, Kante und helle Ecken in der Seltenheitsfarbe). Alle Stilboxen werden einmal gebaut und gemerkt (nichts wird in `_draw` geladen).
- Umgestellt: Inventar (`BagWindow`, `BagBoard`), Lager/Egons Tisch (`ItemBoard`), Rucksack-Brett, Ladenplätze (`ShopSlot`), Erfolge-Seite, Aufheben-Filter, Fenster beim Erreichen, Lexikon-Felder, Titel mit Kontur und Trennlinie (Inventar, Quests, Dungeon-Brett).

## Aufheben-Filter im Inventar – 2026-11-30 (`ccr-fd52d737-e94rc1`)

- `scripts/systems/pickup_filter.gd` (`PickupFilter`, statisch): `max_bombs`, `max_keys` (-1 = keine Grenze), `min_value` (0 = aus), gespeichert in `user://settings.cfg` Abschnitt `pickup_filter` (für alle Spielstände); `step` blättert (-1, 0 … Höchstwert, wieder -1; Wert entlang `meta.json` `pickup_filter.value_steps`); `wants(run, id)` = will der Spieler diese Beute jetzt (Gold, Quest-Steine, `use`-Teile immer; Bomben/Schlüssel bis zur Grenze, alle Schlüsselarten zusammen).
- `Pickup._physics_process` fragt `wants` im Umkreis von 5 m: ungewollte Beute wird weder angezogen noch aufgehoben und blass (`_set_filtered`).
- `BagWindow`: Knopf „Filter“ oben rechts neben „Inventar“ (golden „Filter an“, solange einer an ist), öffnet `PickupFilterPanel` (`scenes/ui/hud/pickup_filter_panel.gd`: drei Zeilen mit − und +). Schließen des Inventars schließt es mit. Test: `test_pickup_filter_play`.

## Erfolge mit Belohnungen und Erfolge-Seite – 2026-11-30 (`ccr-fd52d737-e94rc1`)

- **Daten** (`data/achievements.json`): 56 eigene Erfolge in 7 Gruppen (Abenteuer, Kampf, Bosse, **Jagd**, Bei Egon, Geheimnisse, **Sammler**), jeder mit `tier` 1–5 (`tiers`: Kupfer, Bronze, Silber, Gold, Platin mit Pokal-Bild und Farbe; `group_icons` = eigene Pokal-Reihe je Gruppe). Neue Bedingungen (`Progress.meets`): `met` (so viele verschiedene Gegner), `dungeon_enemies` (jeder Gegner eines Dungeons einmal, `Progress.dungeon_hunt`; ohne `id` aller Dungeons), `achievements` (so viele Erfolge), `all_achievements`. Neu u. a.: Erster Boss, Glut-/Moor-/Wiesen-/Gipfel-/Schlundjäger, Meisterjäger, Dungeon-Legende, Gemetzel, Unaufhaltsam, Wandflüsterer, Pokal-Erfolge 10/25/50/75/alle.
- **Belohnung:** Jeder Erfolg schaltet etwas frei. Ein Item mit `unlock: {"type": "achievement", "id": "<Erfolg>"}` (items.json) geht mit dem Erfolg auf (`Content.achievement_rewards`); je schwerer der Erfolg, desto höher die Relikt-Stufe (Stufe = `item_achievements.tier_by_relic[Relikt-Stufe]`, Test prüft das). 56 der 101 gesperrten Items hängen jetzt an Erfolgen.
- **Jede Freischaltung ist ein Erfolg:** `Content.achievements` baut für jedes andere gesperrte Item (`item_<id>`) und jeden gesperrten Helden (`hero_<id>`) einen Erfolg in der Gruppe Freischaltungen (Bedingung = sein `unlock`, Belohnung = das Item). Diese kommen nicht als zweites Fenster (das Item-Fenster zeigt sie schon).
- `Progress.check_achievements` prüft so lange, bis sich nichts mehr ändert (Erfolge zählen für Erfolge); `unlock_achievement` (Seil) läuft über `_change`, damit Belohnungen aufgehen.
- **Erfolge-Seite** (`scenes/ui/menus/achievements_window.gd`, `AchievementsWindow`, ganz im Code): links die Gruppen mit „erreicht/alle“ und Balken, darunter Filter Alle/Offen/Erreicht; rechts Karten (Pokal, Name, Stufe, Text, Fortschrittsbalken, rechts „Schaltet frei“ mit Item-Bild im Rahmen der Relikt-Farbe, Tooltip mit Text). Erreichte Karten leuchten in der Stufen-Farbe. Kopf: Gesamt „N / M“ mit Balken. Escape/X schließt. Öffnen: Knopf **Erfolge** im Hauptmenü und im Laden; der Lexikon-Reiter Erfolge ist weg.
- **Fenster beim Erreichen** (`UnlockPopup`): Rahmen in der Stufen-Farbe, Titel „Erfolg erreicht! · Gold“, darunter „Schaltet frei: …“.
- Test: `test_achievements` (Daten, Belohnung passt zur Stufe, jede Freischaltung ein Erfolg, Ketten, Seite mit Gruppen und Filter).

## Erfolge-Fenster – 2026-11-28 (`feature/erfolge-fenster`)

- `data/achievements.json`: 38 Erfolge in 5 Gruppen (`groups`: Abenteuer, Kampf, Bosse, Bei Egon, Geheimnisse), Bilder = Pokale aus Smithy. Jeder mit `unlock` wie bei Items (`count`, `kills`, `wins`, `best`, `boss`, `discovered`, `fast_win`); `first_boss` ohne `unlock` schaltet weiter der Code frei (Seil).
- `Progress.check_achievements` läuft nach jeder Fortschritts-Änderung (`_change`) und beim Öffnen des Fensters (zählt auch alten Fortschritt); neue Erfolge holt `take_new_achievements`: im Run `RunState.announce` → Signal `achievement_reached` → Banner im HUD, Zeile auf dem End-Bildschirm (`achievements_run`); im Laden die Meldung oben („Erfolg: …“). `achievement_progress` gibt [geschafft, nötig].
- Fenster: Lexikon, Reiter **Erfolge** (Titel „Erfolge“): Gruppen mit „N / M“, erreichte Pokale farbig, andere grau, beim Darüberfahren Name, Text und Fortschritt („37 / 100“). Öffnen: Knopf **Erfolge** im Hauptmenü und unten im Laden (links von Quests). Test: `test_achievements`.

## Relikt-Stufen 1–10 – 2026-11-28 (`feature/relikt-stufen`)

- `data/relics.json` `tiers` 1–10: Haltbarkeit 5, 5, 4, 4, 3, 3, 2, 2, 1, 1 Dungeons; Preis 40 … 800; Gewicht 10 … 1; Spielerstufe 0, 2, 5, 8, 11, 14, 17, 20, 24, 28; dazu `unlock` (`MetaState.meets`): Stufe 5–6 nach der Glut, 7–8 nach dem Moor, 9 nach der Wiese, 10 nach dem Frostgipfel (`ShopGoods.is_tier_open`).
- Verteilung der 177 Relikte: 12, 14, 16, 20, 22, 22, 22, 18, 16, 15 (vorher 19/24/106/28 auf 4 Stufen). Gerechnet aus der alten Stufe und einer Stärke-Schätzung (Werte, Flags, Boss-/Geheim-Pool, Freischaltung); einzelne Relikte lassen sich in `items` von Hand verschieben.
- Farben: `Rarity` hat jetzt R1–R10 (R9 Uralt türkis, R10 Göttlich himmelweiß, nur für Relikte). Lexikon zeigt „Stufe N · Relikt“, der Chancen-Balken die offenen Stufen als Zahlen.
- Reliktschutz schützt je Skill-Stufe 2 Relikt-Stufen (`relic_keep_tier` 2).

## Trank-Skills und Schutztrank – 2026-11-28 (`feature/trank-skills`)

- Neue Gold-Skill-Gruppe **Tränke** (`skills.json` `traenke`): **Trankgürtel** (600 Gold, ab Stufe 6, Effekt `potion_slots`) gibt einen zweiten Trank-Platz (`MetaState.potion_slot_names`, höchstens `potions.json` `slots_max` 2); **Brauerkunst** (2 Stufen, Effekt `potion_heal`) lässt Heiltränke je Stufe ein halbes Herz mehr heilen (`RunState.potion_heal`, auch im Tooltip).
- Die Helden-Figur baut die Trank-Plätze bei jedem `refresh` neu, wenn sich ihre Zahl ändert (der zweite rechts neben den Füßen, `HeroPanel._build_potion_places`).
- **Schutztrank** (`potions.json` `shield_potion`, ab Moor-Sieg auf dem Tisch): `shield` 2 = ein weißes Schild-Herz; geht auch bei vollem Leben.
- Q trinkt den ersten Trank, der gerade hilft (`RunState.drink_potion`): Heiltrank nur verletzt und ohne Fluch „Kein Heilen“, Schutztrank immer. Test: `test_potion_skills`.

## Mysterium-Raum – 2026-11-28 (`feature/mysterium-raum`)

- `data/mystery_rooms.json`: mit `chance` (30 %) wird auf einer Ebene **ein** normaler Raum zum Mysterium-Raum (`Dungeon._place_mystery`, eigener Zufall): nicht neben dem Start, nicht der Raum des Anführers, kein brennender Raum, keine Stein-Kammer, im ersten Dungeon erst ab Ebene 2, nie im Tutorial. Auf der großen Karte ein lila **?**, bis man ihn betritt (`Minimap._draw_big`).
- `MysteryRoom` (`scenes/run/mystery_room.gd`, Kind des Raums, `DungeonRoom.mystery`) mit den Hooks `on_enter`, `on_fight`, `tick`, `next_wave`, `on_cleared`, `on_leave` aus dem Dungeon. Arten (`types` mit Gewicht):
  - **Wellen** (`waves` 3, `wave_size`): ist der Raum leer, kommt nach 1,2 s die nächste Welle („Welle 2/3“, Grollen); `_clear_room` wartet so lange (`next_wave`).
  - **Zeit** (`seconds` 20): die Truhe schwebt durchsichtig in der Mitte, darüber die Sekunden (ab 5 rot und Ticken); zu spät = „Zu spät!“, Truhe weg.
  - **Dunkel:** Raumlicht, Fackeln und ihr Schein (Gruppe `room_light` in `RoomBuilder`) gehen aus, das Umgebungslicht sinkt (`ambient`, eigene Kopie des Environments, beim Verlassen zurück); nach dem Sieg wieder an.
  - **Verflucht** (`curses`): lila Totenkopf-Zeichen; `fast` = Gegner schneller (`Enemy.hasten`, `speed_mult`), `no_heal` = `RunState.heal_blocked` (Herzen bleiben liegen, kein Trank), `double` = `Dungeon.curse_damage_mult` 2 (`Enemy.hit_damage`). Nach dem Sieg weg, dazu ein Item.
  - **Altar der Wahl:** keine Gegner, zwei Items auf Sockeln; nimmt man eins, versinkt das andere.
- Belohnung (außer Wahl und zu spät): **Mysterium-Truhe** in der Mitte (`chests.json` `mystery`, ohne Schlüssel, golden, 3–4 Dinge, 30 % Item); die normale Raum-Beute (Budget) bleibt.
- Admin (P) → Reise → „Mysterium: waves/timed/dark/cursed/choice“ macht den aktuellen normalen Raum neu zum Mysterium-Raum. Test: `test_mystery_rooms_play`.

## Tod-Zusammenfassung – 2026-11-28 (`feature/tod-zusammenfassung`)

- Jeder Treffer merkt sich seine Quelle (`Player.take_hit(halves, cause)` → `RunState.last_hit_cause`): `enemy:<id>` (Berührung, Schüsse, Strahlen, Bosse, Lava-Riss, Kugel), `trap`, `bomb`, `lava` (Drachenhort), `rock` (Erdbeben). `RunState.death_cause_text` macht daraus Worte.
- End-Bildschirm nach dem Tod: „Getötet von: …“, „Verloren: N Gold, M Beute“ (was nicht im sicheren Platz lag, `Run._count_losses`), „Zeit: m:ss“, „Neuer Rekord: Ebene N!“ (tiefer als `Progress` best floor vor dem Run).
- Egon kommentiert den Tod einmal beim nächsten Besuch (`MetaState.last_death_cause`, `MerchantShop.death_line`, `story.json` `death_lines`: trap, bomb, lava, rock, boss, enemy mit Namen), nach Tutorial, Rubin, Tränken, Relikt und Quest. Test: `test_death_summary_play`.

## Treffer-Gefühl – 2026-11-28 (`feature/treffer-gefuehl`)

- `HitFeel` (`scripts/systems/hit_feel.gd`, Werte `player.json` `feel`): starker Treffer 0,03 s, Kill 0,045 s, Boss-Kill 0,2 s Stillstand (`Engine.time_scale` 0,05, Echtzeit-Timer; nur das Ende des letzten Stillstands lässt weiterlaufen). Aufruf in `Dungeon.on_enemy_damaged`; starker Treffer dazu ein dumpfer Schlag (`melee_hit` tief) und kurzes Wackeln, Boss-Kill starkes Wackeln.
- Getroffen werden wackelt die Sicht (`hurt_shake`). Einstellung „Treffer-Gefühl (Stillstand, Wackeln)“ (`ui/hit_feel`) schaltet beides ab (`Player.shake` fragt `HitFeel.enabled`).
- Beute in `loot_pull` Metern fliegt von selbst zum Spieler (nach der kurzen Pause beim Fallen); Münzen kurz nacheinander klingen immer höher (`HitFeel.coin_pitch`). Test: `test_hit_feel_play`.

## Kleine Reste – 2026-11-28 (`feature/kleine-reste`)

- **Rückfrage beim Hebel** (`MerchantShop.lever_warning`, `shop.json` `lever_confirm_below`): kostet ein Zug Gold und bleiben danach weniger als 100 Gold in der Dose, sagt Egon es einmal; nochmal ziehen = los.
- **Alt = Wert von allem** (`ItemBoard.total_sell_value`): im Lager-Tooltip mit gedrückter Alt-Taste „Alles zusammen: N Gold“ (ohne Gesperrtes und Quest-Steine), sonst der Hinweis „Alt: Wert von allem“.
- **Schuss-Formen (Farbenblind)** (Einstellungen, `ui/shot_shapes`): Gegner-Schüsse haben zusätzlich eine Form je Schaden (`enemies.json` `shot_colors` `shape`: ½ Punkt, 1 Kugel, 1½ Raute, 2 Stern, ab 2½ Kreuz; `Fx.colored_shape`, `EnemyShot.ball_for/ball_kind`).
- **Glutschlund:** Flammen-Löcher in Glutstollen (0–1), Magmakammer und Höllentor (1–2 je Raum); brennende Räume ab Ebene 3 mit 10 % (`fire_floor_chance`).
- **Egon zum Drachen:** neue Sätze in `quest_drachenherz_intro/_done` und Wand-Schriften im Glutschlund (`walls_vulkan`).

## Drachenhort: Endboss des Glutschlunds – 2026-11-28 (`feature/drachenhort`)

- **Halle** (`DragonHoard`, `scenes/run/dragon_hoard.gd`, Daten `data/dragon_hoard.json`): `dungeons.json` vulkan `end_room: "dragon_hoard"`, Endboss `hoard_dragon` (Hortdrache, Bilder aus Smithy: `assets/sprites/npcs/dragon*`, nach vorn schauend, 256×192). Weit weg vom Raster (`Dungeon.HOARD_CELL`), wie Boss-Altar und Räderkluft (`in_end_hall`, `rect_of`, Portal, Admin „Drachenhort“ und „Drachen-Szene überspringen“). Fast dunkel (`ambient` dark 0,03): keine Fackeln, das Licht kommt vom Drachen (rotes `OmniLight3D`, flackert, heller beim Feuer), von Glut in der Luft, später aus den Rissen und vom Lavasee.
- **Szene** (Letterbox, keine Steuerung): Stille, Atmen und Herzschlag aus dem Goldberg, goldenes Licht und Glitzern → Münzen rutschen, Beben → grünes Auge öffnet sich (Licht, Ton) → der Drache steigt aus dem Gold (`dragon_rise`, 9 Bilder), das Gold fliegt im Bogen durch die Halle und bleibt liegen (3 Haufen sind echte Münzen, `Dungeon.drop_gold`), sein Licht wächst → das Leuchten wandert vom Bauch über die Brust zum Maul (`DragonGlow`) → Brüllen, Feuerstoß aus dem Maul, Musik, Kampf (`Dungeon.start_boss_fight`).
- **Leuchten** (`DragonGlow`, `scenes/run/dragon_glow.gd` + `dragon_glow.gdshader`): nur die glühenden Pixel des Drachen-Bildes (vorbereitet als `<bild>_glow.png`), additiv darüber, folgt Bild für Bild; `reveal` lässt es von unten nach oben wandern. `Enemy.charge_glow` vor jedem Feueratem.
- **Angriffe** (`BossBrain`): `fire_breath` (Leuchten steigt, Ziellinie, dann ein Feuerstrom aus dem Maul: `EnemyBeam.flames`, ab Phase 2 schwenkt er), `dragon_flight` (fliegt sichtbar hoch, Schatten folgt dem Spieler, roter Kreis, Absturz mit Druckwelle und Feuerring, danach betäubt), `lava_fissure` (stampft; ein glühender Riss rast auf den Spieler zu, dann schießt Feuer entlang hoch: `FireFissure`, `scenes/objects/fire_fissure.gd`; Phase 3 drei im Fächer), `fire_rain` (Flügelschlag, brennende Steine fallen auf rote Kreise), dazu Fächer und Ring. Angriffe je Phase: `phase_sets`. Schwerer seit 2026-12-04 (`feature/drache-neigung`): kürzere Pausen (`attack_pause` 0,65, Faktor auf `BossBrain.PAUSE`, gilt für jeden Boss mit dem Wert), zwei Fächer nacheinander (`spray_volleys` 2, `VOLLEY_GAP` 0,35 s, der zweite in den Lücken), 9 statt 7 Schüsse je Fächer, Schüsse 7,0 statt 5,5, Ring 18, Feuerregen 6, im Flug wirft er 3 brennende Steine (Phase 2+: 4) auf rote Kreise (`flight_meteors`).
- **Neigung in der Luft** (2026-12-04): Gegner hoch in der Luft (Boss mit `set_jump`, Flieger mit `ai: fly`) neigen ihr Bild zum Spieler hin: `enemy_sprite.gdshader` `tilt` (0 = aufrecht, 1 = ganz zur Kamera), `Enemy._lean_in_air` setzt ihn nach Höhe; Werte `enemies.json` `air_tilt` (`max` 0,6, voll ab `full_at` 5 m).
- **Phase 2 (Wut):** Schrei, Beben, Risse öffnen sich genau auf den Platten, die später einstürzen, und leuchten von unten (Licht darunter). **Phase 3:** Schrei, die Platten aus `collapse` (`.`) glühen pulsierend und wackeln `warn` Sekunden, dann stürzen sie in den Lavasee eine Ebene tiefer (Lava und Lichter erst jetzt sichtbar). Wer über einem Loch steht (nicht fliegend), fällt hinein und ist tot (`RunState.fall_to_death`, ein Extra-Leben setzt auf die nächste gute Platte). Der Drache bleibt dann vor dem Gold (`pinned`, kein Fliegen mehr).
- **Musik:** Szene still; Phase 1 `deep` (Chor, Posaune, Orgel, Gong), Phase 2 `boss` (Chor und Blech), Phase 3 `boss_rock` etwas schneller (`dragon_hoard.json` `music`, `intensity`). Alle Töne der Halle sind `SoundSynth`-Stimmen in der JSON (Atem, Herzschlag, Auge, Brüllen, Grollen, Risse, Münzen).
- Der alte Vulkandrache ist jetzt Boss der Magmakammer. Test: `test_dragon_hoard_play` (ganze Szene, alle Angriffe, Risse, Einsturz, Tod in der Lava).

## Brennender Raum und Flammen-Löcher – 2026-11-28 (`feature/feuer-raum`, noch nicht im Spiel)

- **Brennender Raum** (`FireFloor`, `scenes/objects/fire_floor.gd`): der ganze Boden innerhalb der Wände brennt (Pixel-Feuer-Muster, das sich bewegt, aufsteigende Glut, Licht, Knistern in 3D). `tiles` (3) Steinplatten wandern hintereinander mit `speed` auf einer Runde West → Nord → Süd/Ost (`FireFloor.loop_points`: an einer echten Tür bis an den Durchgang, ohne Tür nur bis nahe der Mitte) und tragen den Spieler. Im Feuer: `damage` halbe Herzen (`take_hit(…, "trap")`, die normale Pause nach einem Treffer gilt), auf einer Platte, im Türdurchgang und fliegend nicht. `Dungeon._rolls_fire_floor` (eigener Zufall je Raum) macht einen normalen Raum dazu: keine Gegner, Steine, Fallen, Kisten, kein Anführer. `Dungeon._tick_fire_floor` ruft `tick()` im aktuellen Raum.
- Daten: `floors.json` `fire_floors` (`chance` 0 = noch nicht im Spiel, eine Ebene kann `fire_floor_chance` setzen). Ausprobieren: Admin (P) → Reise → „Feuer-Raum hier“.
- **Flammen-Loch** (`hazard_types` `flame_vent`, `Hazard` mit `look: vent`): kleines dunkles Loch mit Rand; mit `cycle` [aus, an]: kurz vorher qualmt es, glimmt und zischt, dann schießt eine Flammensäule hoch (Fauchen, Licht) und brennt `cycle[1]` (2) Sekunden; nur dann tut es weh. Noch in keinem Thema; Admin → „Flammen-Löcher hier“. Später z. B. im Glutschlund unter `hazards` eintragen. Test: `test_fire_floor_play`.

## Glut-Risse (Regel der Glut) – 2026-11-28 (`feature/glut-risse`)

- Falle `ember_crack` (`floors.json` `hazard_types`, `look: crack`): statt Stacheln ein Riss-Bild auf dem Boden (`Hazard.crack_texture`, im Code gezeichnet). Mit `cycle` [zu, offen]: zu = dunkel und harmlos, kurz vorher flackert er, offen glüht und brennt er (`Hazard._glow_crack`). Im Goblinstollen 0–2, in der Totengruft 1–2 je Raum; der Rattenkeller (Ebene 1–2) bleibt ohne Fallen. Test: `test_dungeons`.

## Anführer (Mini-Boss) – 2026-11-28 (`feature/mini-boss`)

- `Dungeon._place_leader` (nach dem Bau der Räume, eigener Zufall `hash([Seed, Ebene, "leader"])`): ein normaler Raum, dessen Abstand zum Start am nächsten an der Hälfte des Boss-Abstands liegt (nie der erste Raum, nie der Übungsraum), bekommt `DungeonRoom.leader` = ein Gegner aus `mini_bosses` des Themas; seine normalen Gegner werden halbiert. Ebene mit `mini_boss: false` (erste Ebene der Glut) und das Tutorial: keiner.
- Beim Betreten: `spawn_enemy(id, at, true)` → `Enemy.make_leader` (vor `_ready`): Leben `hp_mult`, Größe `size` (Bild und Körper), Tempo `speed_mult`, goldene Tönung `tint`; `Enemy.is_leader`. Signal `leader_appeared` → HUD zeigt den Boss-Balken in Gold mit „Anführer: Name“, `leader_defeated` blendet ihn aus.
- Besiegt: ganze Beute (`_drop_enemy_loot`), sichere Münzen (`_drop_coins` wie beim Boss), mit `heart_chance` ein Herz; zählt nicht zum Raum-Budget. EXP wie ein Boss mal `exp_share`. Daten: `floors.json` `mini_boss`, Thema `mini_bosses`. Test: `test_leader_play`.

## Geräusche im Raum – 2026-11-28 (`feature/raum-ton`)

- `RoomSounds` (`scenes/run/room_sounds.gd`, Kind `RoomSounds` des Dungeons, pausiert mit dem Spiel): alle `every` [min, max] Sekunden (`floors.json` `ambience`) ein leises Geräusch aus der Liste des Themas (`ambience` [[Art, Gewicht], …]), als 3D-Ton 2,5–6 m vom Spieler entfernt, aber im selben Raum (`distance`). Still in den Hallen der Endbosse (`in_end_hall`) und nach dem Tod.
- Die Arten (`ambience_types`: Tropfen, Quieken, Ketten, Wind, Grollen, Frosch, Blubbern, Grille, Vogel, Knistern, Eis knackt, Heulen, Klingen) sind Stimmen für `SoundSynth` wie die Rufe der Gegner, mit `volume` in dB (Test: höchstens -12). Keine Ton-Dateien nötig.
- Eigener Zufall (`hash([Seed, Ebene, "ambience"])`). Test: `test_room_sounds_play`.

## Wand-Schriften – 2026-11-28 (`feature/wand-schriften`)

- `RoomWriting` (`scenes/run/room_writing.gd`): `Dungeon._add_writings` (nach `_build_doors`) wählt mit `RoomWriting.plan` normale Räume aus (`floors.json` `writings`: `chance` je Raum, `max_per_floor`; nie der Übungsraum des Tutorials), jeder Satz höchstens einmal je Ebene. `add_writing` hängt ein `Label3D` (Name `Writing`) auf die Ost- oder Westwand in Augenhöhe, neben die Tür, falls dort eine ist; leicht schief, blass wie gekratzt.
- Sätze: `data/story.json` `walls` (alle Dungeons) + `walls_<dungeon id>` (nur dort), deutsch = Schlüssel, übersetzt über `Language.translate`. Fakten über Egon daraus stehen in `docs/figuren/EGON_EHRLICH.md`.
- Eigener Zufall (`hash([Seed, Ebene, "writings"])`), der Dungeon-Zufall bleibt gleich. Test: `test_room_writing_play`.

## Stimmung im Dungeon – 2026-11-28 (`feature/stimmung`)

- **Treffer-Blitz:** Gegner-Bilder haben ein eigenes Material (`scenes/actors/enemy_sprite.gdshader`: wie ein Sprite3D, Billboard um Y, Alpha-Schnitt, plus `flash`). Ein Treffer macht den Gegner `Enemy.HIT_WHITE` (0,05 s) ganz weiß, danach die rote Tönung wie vorher (`_flash`). Das Bild setzt `Enemy._set_sheet` auch im Material (`sprite_texture`), sonst bleibt es leer.
- **Fackeln flackern:** `scenes/objects/torch.gd` bekommt von `RoomBuilder._torch` ihr Licht (`light`) und lässt dessen Stärke um ±18 % schwanken (zwei Wellen + langsamer Zufall).
- **Lichthof** (`Fx.halo`): weicher, gestufter Lichtfleck (32×32, additiv, zur Kamera gedreht, ohne Nebel) um Feuerbälle (`Projectile`), Gegner-Kugeln (`EnemyShot`) und Fackeln. Ersetzt Glow: Der Glow des WorldEnvironment ist in GL Compatibility bei ungeschatteten Bildern fast unsichtbar (siehe `docs/ENTSCHEIDUNGEN.md`).

## Raster-Inventar, Rucksäcke, Tutorial im ersten Run – 2026-11-27, `feature/raster-inventar`

- **Dateien:** `scripts/systems/bag.gd` (`Bag`, Raster), `scripts/systems/bag_layout.gd` (`BagLayout`: Formen, Item-Größen, Rucksack-Regeln), `scenes/ui/hud/bag_board.gd` (`BagBoard`: ein Raster auf dem Bildschirm, Drag & Drop, Drehen), `scenes/ui/hud/bag_window.gd` (kompakter), `scenes/shop/backpack_board.gd` + `backpack_window.gd` (Rucksäcke anbauen bei Egon), `scenes/run/dungeon_guide.gd` (`DungeonGuide`), Daten `data/meta.json` „bag“, `data/loot.json` „size“, `data/backpacks.json`, `data/skills.json` Gruppe Rucksack.
- **Inventar als Raster** (wie ein Rucksack-Spiel): 8 × 3 Felder (`meta.json` `bag.columns/rows`). Jede Beute braucht `loot.json` `size` Felder (Fell 2×2, Morscher Zauberstab 4×1, Rubin/Smaragd/Saphir/Diamant 3×3, Erz 1×1 …; fehlt = `default_size`). Ein Platz ist `{id, count, x, y, rot}`. Aufheben legt Beute auf das erste freie Feld (Reihe für Reihe, sonst gedreht); passt sie nirgends: „Inventar voll!“.
- **Sicherer Platz:** eigenes kleines Raster 2×2 (`bag.safe`), liegt im Modell weit rechts (`Bag.SAFE_ORIGIN`), damit nichts über beide reicht. Skill Geheimtasche: je Stufe eine Spalte mehr (`Bag.grow_safe`). Seit 2026-11-28 ein Teil des Inventars wie jeder andere: was dort liegt, zählt und wird benutzt (Bomben, Schlüssel, Gold), Stapel dort füllen sich beim Aufheben, und ist das Inventar voll, kommt Neues dorthin (`Bag.add`/`room_for`/`add_piece`, Inventar zuerst). Einziger Unterschied: bleibt beim Tod (`lose_unsafe`).
- **Fenster (Tab):** in der Mitte das Raster (Felder von Rucksäcken in deren Farbe), darunter der sichere Platz (golden) mit Info; links klein die Figur (60 %) und die Werte, rechts die Karte (132×150), unten die Items. Ziehen = verschieben (grün passt, gelb tauscht, rot geht nicht; gleiche Dinge stapeln, `Bag.move_to`), **R oder Rechtsklick beim Ziehen = drehen** (`BagBoard.rotate_drag`), aus dem Fenster ziehen = fallen lassen, Rechtsklick im Handelsfenster = verkaufen.
- **Rucksäcke** (`data/backpacks.json`): Kräutertasche 2×2, Kupfer 3×3, Eisen 4×2, Silber 4×3, Karawane 5×3. Man bekommt sie im Skillbaum (Gold-Seite, Gruppe Rucksack, Kette; Skill-Effekt `backpack`). Ein neuer Rucksack wird sofort irgendwo angebaut (`BagLayout.first_spot`). Bei Egon Knopf „Rucksäcke (n)“ (links von Skills, n = nicht angebaute): Raster mit Inventar und Rucksäcken, Rucksack ziehen/drehen, auf die Liste ziehen = abnehmen. Regeln (`BagLayout.is_valid`): im Bereich `bag.board`, nichts überdecken, über Kanten mit dem Inventar verbunden (auch über andere Rucksäcke). Gespeichert in `MetaState` „backpacks“ (`place_backpack`, `remove_backpack`, `loose_backpacks`); im Run `Bag.add_backpacks` (`RunState.use_skills`).
- **Tutorial im ersten Run** (`DungeonGuide`, nur wenn `MetaState.guide_done` noch false ist; `Game.start_new_run` setzt `RunState.guided`, nur Ebene 1): Startraum ohne Schrift, Türen zu. Schritte mit grüner Zeile oben im HUD (`Hud.show_guide`): W A S D laufen → mit der Maus umsehen → Linksklick schießen → die Tür zum Übungsraum öffnet sich (`Dungeon.open_guide_door`) → hinein → Übungsratte (`enemies.json` `tutorial_rat`, `damage` 0 = tut nichts, lässt sicher ein Rattenfell fallen) abschießen → Fell aufheben → Tab → Fell in den sicheren Platz ziehen (Zeile auch im Inventar, sicherer Platz pulsiert) → „Gut gemacht!“, `MetaState.finish_guide`, alle Türen offen (`Dungeon.end_guide`).

## Laden als Raster: Lager, Tisch, Reiter Ausrüstung/Inventar – 2026-11-27, `feature/laden-raster`

- **Dateien:** `scripts/systems/item_grid.gd` (`ItemGrid`: Raster-Regeln für Lager und Tisch), `scenes/shop/item_board.gd` (`ItemBoard`: Raster auf dem Bildschirm, Drag & Drop, Drehen, Preise, Leuchten), `scenes/shop/shop.gd` (neues Layout), `scenes/shop/backpack_board.gd` (Reiter Inventar), `MetaState` (Lager, Rucksäcke), `ShopGoods` (`piece_size`, Rucksäcke auf dem Tisch). Das Rucksack-Fenster (`backpack_window.gd`) ist weg.
- **Aufbau** (Skizze des Entwicklers): oben Egons Tisch als Raster 8×4 (`shop.json` `table_grid`; Ware liegt der Reihe nach auf den ersten freien Feldern, `ShopGoods.table_layout`, Preis unten rechts), links zwei Reiter **Ausrüstung** (Figur) und **Inventar** (Inventar des nächsten Runs mit angebauten Rucksäcken und dem sicheren Platz), unten das **Lager** 5 breit × 4 hoch (`meta.json` `stash`), daneben „Kein Platz“ für alles, was nicht hineinpasst. Knöpfe (Hauptmenü, Skills, Dungeons) unten am Rand.
- **Größen** (`ShopGoods.piece_size`): Beute nach `loot.json` `size`, Ausrüstung nach ihrem Platz (`gear.json` slots `size`: Handschuhe 1×1, sonst 2×2), Relikte und Tränke 1×1, Rucksäcke ihre Größe.
- **Lager** (`MetaState.stash`): jedes Teil `{id, count, x, y, rot}`, Beute liegt einzeln, stapelbare Beute (`loot.json` `stack` > 1, z. B. Bomben bis 5) als Stapel (`MetaState.loot_stack`, größere Zahlen werden in volle Stapel geteilt). Bomben auf einen Bomben-Stapel ziehen füllt ihn auf (`stash_stack_at`), aus dem Inventar ohne Ziel-Feld füllen sie erst vorhandene Stapel (`_add_loot`). Egons Tisch: nach jedem Hebel-Zug mit `shop.json` `loot_offers` (Bomben: 50 %, 1–3 Stück, 15 Gold je Bombe, zählt nicht zu `goods_count`, `ShopGoods.make_loot_offer`); gekauft landen sie auf einem Stapel im Lager. Jede Änderung wird „gesetzt“ (`ItemGrid.settle`): Teile ohne Platz bekommen das erste freie Feld oder liegen unter „Kein Platz“ (kein `x`). Ziehen = verschieben (`move_in_stash`, auch tauschen), R/Rechtsklick beim Ziehen = drehen, Rechtsklick = auf den Ankauf-Platz, Klick = anlegen (Ausrüstung) bzw. anbauen (Rucksack).
- **Dungeon-Beute bei Egon** (2026-11-30, `feature/egon-beute-verkauf`): `ShopGoods.roll` legt nach den Bomben `shop.json` `dungeon_loot` `count` [0, 4] Stück Beute auf die letzten freien Tisch-Plätze, jedes `{id, count 1, price}` mit `price` = `loot.json` `value` × `price_mult` (1,5). Auswahl `ShopGoods.dungeon_loot_pool`: was Gegner der offenen Dungeons fallen lassen (`Content.dungeon_enemies`, `loot.json` `enemies`), ohne Quest-Steine, `value` 0 und `skip`. Ein Stück bleibt nur, wenn es im Tisch-Raster Platz hat und nichts anderes verdrängt (`ShopGoods.table_layout`, vorher in `MerchantShop`). Kaufen wie Bomben (`MetaState.buy`). Test `test_dungeon_loot_shop`.
- **Rucksäcke als Gegenstände:** Skill lernen legt den Rucksack ins Lager; auf Egons Tisch kommen sie auch (`shop.json` `backpack_chance`, `backpacks.json` `price`, `unlock`). Aus dem Lager auf den Reiter Inventar ziehen = anbauen (`MetaState.attach_backpack`), angebaut verschieben (`place_backpack`), zurück ins Lager ziehen = abnehmen (`detach_backpack`). Jeder Rucksack nur einmal angebaut.

## Drag & Drop im Laden, Egons Quests, Skillbaum zur Seite – 2026-11-27, `feature/laden-raster`

- **Drag & Drop** (`MerchantShop`): Tisch → Lager = kaufen (genau auf das Feld, `MetaState.buy(index, false, cell, rot)`), Lager → Tisch = verkaufen (`MetaState.sell`), Lager → Platz an der Figur = anlegen (`MetaState.equip(index, slot)`, auch Tränke und Relikte), Figur → Lager = ablegen (`unequip(slot, cell, rot)`). Beim Ziehen ist das Bild unter der Maus; darunter grün (geht) oder rot (geht nicht): Raster (`ItemBoard`) und einzelne Plätze (`ShopSlot.set_drop_hint`). Der Ankauf-Platz ist weg.
- **Quests** (`data/quests.json`, `scripts/systems/quests.gd`, `scenes/shop/quest_window.gd`): eine Kette Glut → Moor → Wiese → Frostgipfel → Glutschlund. Offen ist eine Quest, solange ihr Dungeon offen und sie nicht erledigt ist; dann lässt der Endboss im Boss-Altar ihren Stein fallen (`Quests.drop_for`, nur wenn der Spieler ihn nicht schon im Lager oder in der Tasche hat; nach der Abgabe nie wieder). Steine (`loot.json` `quest: true`) sind unverkäuflich (Egon und der Händler im Dungeon). Am Boden klingen sie (`Pickup._hum`, `loot.json` `quest_sound`: Ton `sound`, alle `every` s, erster nach `first` s, 3D über `AudioManager.play_sound_at`); Test `test_quest_hum_play`.
- **Abgeben:** Stein auf den **Quest-Platz** oben rechts ziehen (statt Ankauf) oder im Quest-Fenster (Knopf **Quests** unten, „Quests !“ wenn ein Stein bereitliegt) „Abgeben“. `MetaState.deliver_quest`: Quest erledigt, Dungeons mit `unlock` `{"quest": id}` öffnen sich, Egon zieht um (`MetaState.location`, `quests.json` `locations`: anderer Hintergrund im Laden, Ortsname neben dem Gold), Gold in die Dose. Egon sagt `story.json` `quest_<id>_intro` einmal, wenn die Quest neu ist, und `quest_<id>_done` bei der Abgabe.
- **Dungeons öffnen nur noch über Quests** (`dungeons.json` `unlock` `quest`); Siege zählen weiter für Materialien bei Egon. Egons alter erster Auftrag (Rubin vom ersten Boss, Seil) bleibt zusätzlich.
- **Skillbaum:** Stufen eines Skills stehen nebeneinander in einer Zeile (links nach links, rechts nach rechts, `SkillTree._level_cell`); Skills einer Kette stehen in Zeilen darunter, die Linie läuft am inneren Rand.

## Das Inventar bleibt zwischen den Runs – 2026-11-27, `feature/inventar-bleibt`

- Was man aus dem Dungeon mitbringt, bleibt im **Inventar** (`MetaState` „bag“, `bag_places`) auf seinen Feldern, auch im sicheren Platz. Der nächste Run startet damit (`Game.start_new_run` → `Bag.restore`). Ins Lager kommt nur, was im Inventar keinen Platz hat, und Egons Auftrags-Rubin (er nimmt ihn aus dem Lager).
- Im Laden, Reiter **Inventar**: das Raster mit Rucksäcken und Beute (`BackpackBoard`), darunter der sichere Platz (`ItemBoard`). Beute ziehen: im Inventar verschieben (`move_in_bag`), ins Lager (`bag_to_stash`), aus dem Lager zurück (nur Beute, `stash_to_bag`), auf den Tisch = verkaufen (`sell_from_bag`), Quest-Stein auf den Quest-Platz (`deliver_quest_from_bag`). Ein Rucksack mit Beute darin lässt sich nicht verschieben oder abnehmen (`backpack_in_use`).
- Die linke Spalte im Laden ist breiter (Felder des Inventars ~15 px statt 9); Tisch, Lager, Hebel und Quest-Platz sind nach rechts gerückt (`MerchantShop.MIDDLE_X`), der Tisch hat 20-px-Felder.

## Admin-Menü im Laden – 2026-11-27, `feature/admin-laden`

- **P** in Egons Laden (nur `OS.is_debug_build()`, also aus dem Editor) öffnet `ShopAdminMenu` (`scenes/shop/shop_admin_menu.gd`); P oder Esc schließt. Texte nur Deutsch, nicht übersetzt (wie `AdminMenu`).
- **Geben:** Ausrüstung (mit Seltenheit), Relikte, Tränke, Rucksäcke und Beute ins Lager, „Geben + anlegen“, Lager leeren. **Laden:** Gold in die Dose (+100/+1000/+10000), Dose leeren, neue Ware gratis, Tisch leeren, Hebel wieder gratis, neuer Tag. **Fortschritt:** +1 Stufe, +5 Skillpunkte, Dungeon (oder alle) geschafft, Quest ohne Stein erledigen (Egon zieht um), Tour überspringen, Rubin abgegeben, Tränke frei, Trank-Vorführung zeigen, Laden neu öffnen.
- Die Regeln dafür stehen in `MetaState` (`admin_*`); danach zeigt der Laden alles neu (`MerchantShop.refresh_all`).

## Münzen von Gegnern – 2026-11-27, `feature/admin-laden`

- Gegner lassen **Münzen** fallen (`data/loot.json` `coins`): normale Gegner mit `chance` (Glück hilft) `amount` Münzen, Bosse immer `boss_amount`, je tiefere Ebene `per_floor` mehr (`Dungeon._drop_coins`). Sie liegen als ein Häufchen Beute `gold` am Boden.
- Aufheben legt sie ins Inventar (`RunState.add_coins`); eine Münze ist ein Stück Beute „Münze“ (Bild `sprites/ui/slot/coin.png`), **bis 999 auf einem Feld** (`loot.json` `gold.stack`), mehr kommt aufs nächste Feld. Nach dem Run kommen sie in die Dose, beim Tod sind sie weg (außer im sicheren Platz) – wie vorher das Gold vom Händler im Dungeon.

## Ausrüstung im Inventar, Rucksack-Grenze – 2026-11-27, `feature/ausruestung-im-inventar`

- **Ausrüstung, Relikte und Tränke** lassen sich im Laden aus dem Lager ins Inventar ziehen (auch in den sicheren Platz) und kommen mit in den Dungeon. Ein Platz im `Bag` ist dann ein Teil mit eigenen Feldern (`rarity` / `relic`, `left` / `potion`), Anzahl 1, Größe nach `ShopGoods.piece_size` (`Bag.is_piece`, `size_of`, `put_place`, `add_piece`, `fits_piece`). Im Dungeon: verschieben ja, fallen lassen nein (es gibt kein Bodenbild dafür), der Händler kauft sie nicht. Beim Tod weg, außer im sicheren Platz; nach einem guten Run wieder im Inventar zu Hause. Ins Lager zurück mit Seltenheit.
- **Rucksack-Grenze:** `meta.json` `bag.backpack_slots` (1) + Skill **Rucksack-Platz** (`rucksack`, `effect.backpack_slots`, 2 Stufen), höchstens `bag.backpack_max` 3 = `MetaState.backpack_limit` (seit 2026-11-29; vorher Rucksack-Riemen mit 4 Stufen und Skills, die Rucksäcke schenkten). Anbauen über der Grenze geht nicht (rot). Über dem Inventar im Laden steht „Rucksäcke 1/2“.
- **Skillbaum:** die Rucksack-Kette steht nebeneinander (links nach rechts); Ketten in derselben Zeile bekommen eine gerade Linie von der letzten Stufe (`SkillTree.build`). Gruppen Relikte und Laden nach rechts gerückt.
- **Ziehen:** das Bild unter der Maus nimmt die Feldgröße des Rasters an, über dem es gerade ist (`BagBoard.fit_preview`, `DragPreview.use_cell`).
- **Tab-Fenster im Dungeon:** feste Größe (`BagWindow.PANEL_SIZE` 300×292), Beschreibung mit fester Fläche (200 px breit, 7 Zeilen); das Fenster springt beim Überfahren nicht mehr.

## Bauarten der Ausrüstung – 2026-11-27, `feature/bauarten`

- Jedes Teil auf Egons Tisch bekommt eine **Bauart** seines Platzes (`gear.json` `types`, `ShopGoods.pick_type`); das Teil merkt sie sich als `type` (Tisch, Lager, Inventar, Figur). Normal = ohne Feld.
- Werte: `ShopGoods.stats(id, rarity, type)` = eigene Werte × `mult` der Bauart × Seltenheit, dazu `stats` der Bauart (Vor-/Nachteile, wachsen nicht). `RunState.use_gear` nimmt sie; Schild-Herzen nie unter 0.
- Bauarten: Waffe Schwer (+60 % Schaden, langsamer) / Leicht (−40 % Schaden, schneller) / Weitreichend (+Reichweite, −20 % Schaden); Kopf Visier (mehr Schild, −Glück) / Kapuze (weniger Schild, +Glück); Brust Platte (mehr Schild, −Tempo) / Leder (weniger Schild, +Tempo) / Robe (kein Schild, schneller schießen); Hände Kampfhand (mehr Schaden, −Tempo) / Diebeshand / Flinke Hand; Beine Schwer / Leicht; Füße Sprint (viel Tempo, −½ Schild-Herz) / Eisenschuh (kein Tempo, +½ Schild-Herz) / Glücksschuh.
- Beschreibung: „Eisen-Brustplatte (Platte)“, darunter jeder Wert mit + oder − (`ShopSlot.stat_line`; schneller schießen als „Angriffstempo +18 %“). Admin-Menü im Laden: „Bauart würfeln“.

## Weniger Beute, Egons Dankeschön – 2026-11-28, `feature/weniger-beute`

- **Beute-Budget je Raum** (`data/loot.json` `room_budget`): `drops` (1) Dinge gibt ein Raum höchstens her, Glück gibt `luck_extra` je Punkt mehr (abgerundet). Normale Gegner lassen je höchstens eins fallen (`Dungeon._drop_from_normal`): erst Beute (dann nur 1 Stück), sonst Münzen, sonst Herz/Bombe (`enemies.json` `drop_chance`). Die Raum-Belohnung beim Leeren (`floors.json` `room_drops`) zählt mit. Ist das Budget weg (`DungeonRoom.drops_left`, `Dungeon.room_drops_left`), fällt nichts mehr. Bosse (Beute + Münzen wie bisher), Schlüssel und Quest-Steine zählen nicht. Münz-Chance 0,6 → 0,25.
- **Bomben-Raum** (2026-11-29, `data/loot.json` `bomb_room`): beim Bauen der Ebene wird mit `chance` (0,8) ein normaler Raum mit Gegnern (nicht der Übungsraum) zum Bomben-Raum (`DungeonRoom.bomb_room`, `Dungeon._place_bomb_room`, eigener Zufall). `_clear_room` lässt dort einmal sicher eine Bombe fallen, außerhalb des Raum-Budgets. Unsichtbar.
- **Laden: Ton, Schnellverkauf, Werte** (2026-11-29): Beute ins Inventar legen klingt wie im Lager (`pickup`), der kleine Jingle (`unlock`) nur noch beim Rucksack-Anbauen (`BackpackBoard._drop_data`). Rechtsklick auf Beute im Reiter Inventar oder im sicheren Platz verkauft sie an Egon (`BackpackBoard.sell_clicked` / `ItemBoard.right_clicked` → `Shop.quick_sell_from_bag` → `MetaState.sell_from_bag`). Rechts neben dem Helden (der jetzt bei x 8 steht) zeigt `HeroStats` (`scenes/shop/hero_stats.gd`) die Werte des nächsten Runs (Vorschau-`RunState` mit `use_gear` + `use_skills`, `record_progress` aus); „(?)“ neben Glück erklärt Glück mit den echten Zahlen aus `loot.json`, `floors.json` `room_drops`, `chests.json`, `player.json` `luck_drop`.
- **Fluchtseil** (2026-11-29, `loot.json` `escape_rope`, 1×2, `use` `rope`; Tausch `trades.json` `fluchtseil`: 3 Rattenfelle + 2 Kupfererz): Doppelklick im Tab (`BagBoard.double_clicked` → `BagWindow._on_double_click` → `Dungeon.use_from_bag`) verbraucht es, das Fenster schließt, ein `Rope` fällt 1,4 m vor dem Spieler herab (bei einer Wand in die freieste Richtung). Anfassen → `escape_rope_grabbed` → `RunScene._on_escape_rope_grabbed`: hochklettern wie beim Seil nach dem ersten Boss, alles kommt mit nach Hause. Nur ein Seil gleichzeitig. Doppelklick liest auch die Fluchtrolle.
- **Dankeschön für den Rubin:** `MetaState.deliver_ruby` legt `ruby_reward()` ins Lager (`meta.json` `ruby_quest` `reward_relic` = Moorherz, `reward_runs` = 4 Runs). Im Laden leuchtet es auf, Egon sagt `story.json` `ruby_reward`.

## Behälter im Lager, Tausch bei Egon – 2026-11-28, `feature/behaelter-tausch`

- **Behälter** (`data/containers.json`, Regeln in `ShopGoods` und `MetaState`): ein Teil im Lager `{id, container: true, uid, items}` mit Größe `size`. Arten (`kind`): `relic`, `gear` (Rüstung ohne Waffen), `weapon`, `loot` (Beute ohne Münzen und Quest-Steine; `ShopGoods.kind_of`). Jedes Teil braucht einen Platz (`slots`), gleiche Beute stapelt bis `stack`. Klein: Reliktdose 3, Rüstungsständer 4, Waffenständer 3, Materialbeutel 4 (×10); groß: Reliktruhe 8, Rüstungskiste 8, Waffenschrank 6, Materialfass 8 (×25).
- `StashContainers.container_put(uid, index)` / `container_take(uid, slot, cell, rot)` (Beute einzeln heraus), `container_fits`, `container_items`, `container_index(uid)`. Die `uid` vergibt `_owned` (Zähler `next_uid`), damit der Laden ein offenes Fenster wiederfindet, auch wenn sich die Lager-Reihenfolge ändert.
- Behälter gehen nicht ins Inventar/in den Dungeon (`Bag.is_known` kennt sie nicht), lassen sich nur leer verkaufen (`sell_price` 0 und `MetaState.sell` lehnt ab), Egon legt sie manchmal auf den Tisch (`shop.json` `container_chance`, `unlock`).
- **Im Laden:** Klick auf einen Behälter öffnet `ContainerWindow` (über dem Lager, 4 Plätze je Reihe, X schließt). Teil auf einen Platz ziehen = hinein; Platz ins Lager ziehen = heraus; ein Teil im Lager direkt auf den Behälter ziehen = hinein (`MerchantShop._container_under`).
- **Tausch** (`data/trades.json`, `Trades`, `Trades.trade`): dritter Reiter „Tausch“ links (`TradePanel`). Jedes Angebot: `give` {Beute: Anzahl} → `get` (Behälter, Rucksack, Trank oder Relikt mit `runs`), `unlock` wie bei Dungeons; gesperrte stehen grau mit Grund da. Gezählt wird alles zu Hause (`Trades.home_count`: Lager, Kein Platz, Inventar, Behälter), genommen zuerst aus „Kein Platz“, dann Lager, Inventar, Behälter. Das neue Teil leuchtet im Lager kurz auf, Egon sagt `barks.traded`.
- **Größeres Lager** (2026-11-28, `feature/sicherer-platz-leiter`): `trades.json` `lager_gross` (1 Rubin + 1 Bernstein) hat `get` `stash_columns: 5` und `once: true`: das Lager wird 10×4 statt 5×4 (`MetaState.stash_grid` = `meta.json` stash + `stash_extra_columns` im Spielstand), kein neues Teil; was unter „Kein Platz“ lag, rückt ins Lager. Einmalige Tausche merkt sich `trades_done`; danach steht das Angebot grau mit „Schon getauscht“ da.
- Admin-Menü (P): Behälter geben.

## Bomben und Schlüssel im Inventar – 2026-11-28, `feature/bomben-schluessel`

- **Bomben und Schlüssel sind Beute** (`data/loot.json`): `bomb` (stapelt bis 5 auf einem Feld), `key` (zerbrechlicher Schlüssel, `key: true`, `fragile: true`, stapelt nicht), `iron_key` (Eisenschlüssel, `key: true`, stapelt nicht, hält ewig). Sie liegen im Raster-Inventar wie alles andere: verschieben, in den sicheren Platz legen, fallen lassen; am Boden liegen sie als Beute (`Dungeon._drop` macht aus „bomb“/„key“ Beute).
- `RunState.bombs` / `keys` zählen nur, was im Inventar liegt (wie die Münzen). `add_bombs` / `add_keys` legen hinein, was nicht passt, fällt vor die Füße (`loot_overflow`). `use_bomb` nimmt eine Bombe heraus, `use_key` zuerst einen zerbrechlichen Schlüssel, dann einen bleibenden (`key_ids`).
- **Zerbrechliche Schlüssel** (aus dem Dungeon: `key_chance`, Händler, Items mit `give.keys`) zerbrechen beim Verlassen: `MetaState.end_run` lässt alles mit `fragile` weg, der End-Bildschirm zeigt „Schlüssel zerbrochen: n“ (`RunState.fragile_keys`). **Eisenschlüssel** kommen im Inventar mit nach Hause und wieder mit hinein; es gibt sie bei Egon im Tausch (`trades.json` `eisenschluessel`: 3 Kupfererz + 2 Eisenerz; `get` kann jetzt auch `loot` sein).
- Keine Start-Bombe mehr (`player.json` `bombs` 0, Wunsch 2026-11-28). Wäre der Wert größer: `RunState.top_up_start` füllt nur auf, was fehlt, nachdem `Game.start_new_run` das Inventar von zu Hause zurückgelegt hat; Bomben von zu Hause stapeln sich so nicht mit Gratis-Bomben.

## Rucksäcke als Behälter, gleiche Art mehrmals, Trank beim bezahlten Hebel – 2026-11-29, `fix/rucksaecke`

- Angebaute Rucksäcke: Platzierung `{id, key, x, y, rot}`; `BagLayout.key_of` (alte Spielstände: key = id), `new_key` gibt „id#2“ usw. `Bag.cells` speichert den key. `MetaState.place_backpack` / `detach_backpack` / `backpack_in_use` nehmen den key.
- Im Lager ist ein Rucksack `{id, backpack, uid, items}` und wird wie ein Behälter behandelt (`ShopGoods.is_box`, `container_data` liefert für Rucksäcke `kind: "bag"`, Plätze = Breite × Höhe, Beute stapelt wie im Inventar). `StashContainers.box_uid` gibt alten Rucksäcken eine uid. `attach_backpack` legt den Inhalt zuerst auf die eigenen Felder, sonst irgendwo ins Inventar (passt etwas nicht: nichts ändert sich). `detach_backpack` packt alles, was (auch halb) auf seinen Feldern liegt, hinein; Quest-Steine/Gold verhindern das Abnehmen. Ein voller Rucksack ist unverkäuflich.
- `container_put` legt Beute jetzt mit ihrer Anzahl hinein (vorher wurde sie zu einem Stück mit `rarity`).
- `ShopGoods.roll(rng, pulls, paid)`: jeder Tisch hat `potions.json` `always_potion` (Heiltrank, 25 Gold), mit `table_chance` dazu ein stärkerer (`pick_strong_potion`), beides erst nach Egons Trank-Vorführung (seit 2026-11-29; vorher nur beim bezahlten Hebel).

## Fluchtrolle, Schlüssel in Truhe und Geheimraum, Quest-Hover – 2026-11-29, `feature/schriftrolle-quest-hover`

- **Fluchtrolle** (`loot.json` `escape_scroll`, Beute mit `use: "escape"`): `Dungeon._check_floor_cleared` würfelt einmal je Ebene, sobald alle Räume vom Typ `normal` geräumt sind (aus `_clear_room` und beim Betreten leerer Räume), nur in den Dungeons der Liste. Rechtsklick im Tab außerhalb des Händlers → `Dungeon.use_from_bag` nimmt die Rolle weg und sendet `escape_read` → `RunScene._on_escape_read` endet den Run wie die Flucht an der Leiter (Tasche kommt heim).
- **Schlüssel-Extras**: `chests.json` Art `keys` = [[Loot-Id, Chance]] (Mysterium-Truhe), `loot.json` `secret_room.keys` (Geheimraum), beide plus Glück (`luck_bonus`); Schlüssel von normalen Gegnern `key_chance` + `key_luck` je Glückspunkt (`Dungeon.key_chance_for`, auch in der Glück-Erklärung im Laden).
- **Laden**: oben rechts nur „Quest“ (`_quest_title`), der Quest-Platz ist `_quest_popup` und zeigt sich in `_update_quest_popup` (aus `_process`), solange die Maus über Wort oder Popup ist und kein Fenster offen ist; Steine lassen sich auch auf das Wort ziehen. Bereit-Check: `DungeonBoard.show_warning` (Brett bleibt offen, Knopf „Trotzdem betreten“).


## Festes Brett, Behälter-Fenster, Gold als Item, Stapel teilen – 2026-12-02, `feature/brett-behaelter-fenster`

- **Dungeon-Brett** (`DungeonBoard.SIZE` 460 × 270): Dungeon-Liste und Beschreibung liegen in `ScrollContainer`n (nur senkrecht), Namen in der Liste werden mit „…“ gekürzt (ganzer Name im Tooltip), „Betreten“ steht fest unter der Beschreibung. Test: `test_lexicon_board` (Größe bei jedem Dungeon und mit Egons Warnung gleich).
- **Behälter-Fenster** (`ContainerWindow`): je geöffnetem Behälter ein eigenes Fenster (`Shop._container_windows`: uid → Fenster, `toggle_container`, `get_container_window(uid)`, `container_windows`). Neue Fenster rechts neben dem Lager, jedes etwas versetzt. Titelleiste halten = verschieben (`move_by`, `keep_inside`: bleibt über der Knopfleiste auf dem Bildschirm), Klick = nach vorn (`raised`), X/Behälter weg = `closed`, der Laden vergisst es. `_refresh` frischt alle auf, ohne sie zurückzusetzen.
- **Gold als Item:** keine Goldanzeige oben links mehr (Ort steht unter dem Tag). Die Dose ist Quelle und Ziel: ziehen = Goldstapel (`Bag.GOLD`, höchstens ein Stapel = 999) für das Inventar (`MetaState.box_to_bag`, `box_fits_bag`; `BackpackBoard` kennt `from` „box“), Goldstapel aus dem Inventar auf die Dose = zurück (`bag_to_box`). `bag_to_stash` und das Lager lehnen Gold ab, `store_all` legt es in die Dose. Kaufen, Hebel, Skills zahlen nur aus der Dose. Im Run ist das Gold normales Tasche-Gold (Händler, Tod = weg außer im sicheren Platz); `end_run` legt es in die Dose und zählt mitgenommenes Gold nicht als verdient (`_gold_in`).
- **Stapel teilen** (`StackSplit`, `SplitMenu`): stapelbar = `loot.json` `stack` > 1 (Gold, Bomben). Ziehdaten merken Shift beim Start (`"split"`), Shift beim Ablegen zählt auch. Dann fragt `SplitMenu` („Wie viele?“, Regler + Zahl, Enter/„Nehmen“, Esc/Klick daneben = nichts) und nur so viele wandern. Laden: `StackSplit.ask_home` / `home_move` kürzt den Quell-Stapel, macht den normalen Zug und legt den Rest zurück auf sein Feld (oder den Stapel dort, sonst irgendwo am selben Ort); geht das nicht, wird alles zurückgesetzt (nichts geht verloren). Gilt für Lager, Inventar, sicheren Platz, Behälter und Dose. Dungeon-Tasche: `Bag.split_move` (gleiche Regel, `stack_onto`, `put_back`). Test: `test_gold_split`.

## Behälter im Inventar öffnen – 2026-12-02, `feature/behaelter-im-inventar-oeffnen`

- `StashContainers` findet einen Behälter über seine uid im Lager **oder** im Inventar/sicheren Platz zu Hause (`_find`: `IN_STASH`/`IN_BAG`, `box_of`, `bag_index`, `bag_box_uid`) und speichert ihn dort, wo er liegt (`_save`: nur Lager und/oder Tasche, die sich geändert haben). Alle bisherigen Funktionen (`container_items`, `container_put`, `container_move`, `container_take`, `container_to_bag`) gehen für beide Orte; neu `container_fits_from_bag`/`container_put_from_bag` (Teil aus dem Inventar in den Behälter, auch wenn der Behälter selbst im Inventar liegt), `items_of(box)`, `write_items` (für `StackSplit`).
- Laden: Klick (ohne Ziehen) auf einen Behälter im Inventar (`BackpackBoard.clicked`, neu) oder im sicheren Platz (`ItemBoard.clicked`) → `Shop._on_bag_clicked` → `toggle_container(uid)`. Das `ContainerWindow` nimmt jetzt auch Ziehen aus dem Inventar (`from` „bag“).
- Dungeon: `BagWindow.toggle_container` bei Rechts- oder Doppelklick auf einen Behälter der Run-Tasche zeigt ein `ContainerWindow` im Modus `read_only` (`show_read_only(box)`: kein Ziehen, `judge` = 0), rechts neben dem Inventar; nach jedem Ablegen neu (`_refresh_peek`), beim Schließen des Inventars zu. Die Beschreibung sagt dort „Rechtsklick: hineinschauen“. Test: `test_container_in_bag`.
- Herausziehen im Dungeon (2026-12-02, `feature/dungeon-schluessel-rausziehen`): das Fenster heißt dort `in_run` (`ContainerWindow.show_in_run`), seine Ziehdaten tragen `uid` und `in_run`. `BagBoard.box_index_of` findet die Tasche in der Run-Tasche, `Bag.box_fits`/`Bag.take_from_box` legen das Teil auf das Feld (Beute so viel, wie dort passt, Rest bleibt im Behälter; `Bag.box_items`). Hinein nimmt das Fenster im Dungeon nichts (`judge` = 0).
