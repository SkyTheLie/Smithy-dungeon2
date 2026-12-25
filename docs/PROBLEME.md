# Bekannte Probleme

- Alle Zahlen (Schaden, Leben der Gegner, Preise, Drop-Chancen) sind ein erster Vorschlag, nicht ausbalanciert.
- Gegner gehen um Steine herum (`RoomPaths`, seit 2026-12-25), aber nicht um Fallen und Abgründe; Schützen schießen auch, wenn ein Stein dazwischen steht.
- Beim Laden einer Ebene kam einmal ein einzelnes Bild mit 193 ms (Glutschlund, Ebene 6), Ursache offen.
- Gegner-Bilder sind Seitenansichten aus Smithy (kein Bild von vorne/hinten).
- Die Grafik wurde noch nicht im Spiel angesehen, nur headless getestet. Beim ersten Start auf Größen achten (Gegner, Fackeln, Sockel, Texte auf dem Boden).
- Gegner-Kugeln, Funken und Puffs sind im Code gezeichnete Kreise (`Fx`), mit Absicht: Farbe/Form zeigen die Angriffsart.
- Kein Gamepad.
- Wer einen Run über Pause → Hauptmenü verlässt, verliert das Gold aus dem Dungeon-Shop (wie beim Tod); das Gold zu Hause bleibt in der Dose.
- Das Repository hat gemischte Zeilenenden (LF/CRLF, von Dungeon Smithy geerbt). Geänderte Dateien behalten ihre Zeilenenden; eine `.gitattributes` zum Vereinheitlichen wäre ein eigener Schritt.
- Waffen: Glutschwert, Kriegsaxt und Kriegerschwert, Jagdbogen und die Feuerstäbe verbinden sich seit 2026-12-25 mit Feuerlanze und Pulverhandschuh; andere Waffen-Items (z. B. Brotkanone) werden vom Strahl weiter verdrängt.
- Riesenkeiler (Moor, Ebene 1–2) ist nach dem Balance-Bot viel schwerer als die Moormutter; selbst prüfen (`docs/BALANCE.md`).

## Ideen (Backlog)

Synergie-Lücken und Waffen-Kreuzungen: `docs/SYNERGIEN.md`. Weitere Themen, aktive Items mit Aufladung, Truhen, Champion-Gegner, eigene Musik, Bodenfeuer, Gift-/Feuerbomben, schwarze Herzen, Übungsgegner im Testraum. Aus dem Guide noch offen: Tages-Run (fester Seed pro Tag), Herausforderungen, schwerer Modus, Ehrenrunde (neuer Run mit einem Teil der Items), Zeit-Räume (z. B. Boss-Ansturm, wenn eine Ebene schnell geschafft wird). Ausführliche Liste: `docs/ITEM_IDEEN.md`.

Bekannt: Werte sind noch nicht ausbalanciert (203 Items, 6 Ebenen, Bosse). Krieger-Freischaltung (Ebene 3) ist ein Vorschlag. Die Waffe in der Hand ist ein Item-Bild ohne Animation außer dem Schwung. Gegner-Laute sind einfache Synth-Töne. Blaue Herzen gibt es nur über Items und Schrein/Opferstein, nicht als Pickup am Boden. Doppel-/Mehrfachschuss: bei gerader Schusszahl fliegt kein Schuss genau zum Fadenkreuz (Fächer 7° je Schuss). Zufallseffekte (`chance`) wirken nicht beim Strahl.

- **2026-11-26 · Run-Shop-Preise ungeprüft:** Gold im Run kommt jetzt nur aus verkaufter Beute (4 Taschen-Plätze, Beute stapelt nicht, Werte 1–30). Item 15, Herz 3, Bombe/Schlüssel 5 sind ein erster Vorschlag, im Spiel ausprobieren. Die Spardose (freischalten mit 55 Gold gleichzeitig) ist damit schwerer zu bekommen.

- **2026-11-27 · Balance nur gerechnet:** Alle Werte der vier Dungeons kommen aus `assets/_reference/balance/balance.py`, nicht aus dem Spielen. Prüfliste: `docs/BALANCE.md`.
- **2026-11-27 · Fallen:** die Bodenfallen haben seit 2026-12-04 Bilder (`assets/sprites/traps/`); seit 2026-12-04 auch Pfeil-Löcher, Druckplatten und der Feuer-Boden; seit 2026-12-04 auch die ausfahrenden Stacheln (`traps/spike_iron.png`, `spike_ice.png`) und der Stachelkranz am Stachelstein (`objects/spike_stone_ring.png`). Die Tauben auf den Fallen sind seit 2026-12-04 weg (Wunsch des Entwicklers). Fallen der Welt treffen absichtlich keine Gegner; eigene Fallen des Spielers (Logik fertig) hat noch kein Item.
- **2026-11-27 · Chinesisch:** das Material „Gold“ nutzt den Text „Gold“ (= 金币, Münzen) aus dem übrigen Spiel.
