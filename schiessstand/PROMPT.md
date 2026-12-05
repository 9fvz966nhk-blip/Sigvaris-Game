# Auftrag: Schiessstand mit zerstörbarer Kiste

Lies zuerst `CLAUDE.md`. Baue dann in diesem Godot-Projekt den folgenden Prototyp, **Phase für Phase**. Nach jeder Phase muss das Spiel mit F5 laufen. Melde dich nach jeder Phase kurz mit dem, was ich testen soll, und mach dann mit der nächsten weiter.

## Vorbild
Ein Top-down-Devlog-Video: Ein Soldat steht auf hellem Betonboden vor einer Schiessbahn. Oben steht eine Holzkiste, daneben Gruppen roter Gasflaschen. Schiesst er auf eine Flasche, gibt es einen Feuerball, Funken und schwarzen Rauch, und benachbarte Flaschen gehen mit hoch. Die Explosion reisst **nur die Seite der Kiste weg, die zur Explosion zeigt**, und die Holzsplitter fliegen weg und bleiben liegen.

## Spielwelt
- Fenster und Viewport im Hochformat **400 × 700**, Stretch-Modus `canvas_items`, Aspekt `expand`.
- Boden: hellgrau `#c9cbc6`, Rasterlinien alle 40 px (dunkelgrau, ca. 16 % Deckkraft).
- Schiessbahn bei y = 560: zwei dicke dunkle Linien (y 560 und 620), senkrechte Trenner, Beschriftung „5 m“, „10 m“, „15 m“ und darunter gross und halbtransparent „SHOOTING LANE ››“.
- Kiste: Mitte bei (200, 190).
- Flaschengruppen: 6 Stück um (310, 250), 1 Stück bei (254, 195) direkt an der Kiste, 4 Stück um (90, 340).
- Spieler startet bei (200, 470) und darf sich nur zwischen y = 430 und y = 680 bewegen.

## Phase 1 – Grundgerüst und Spieler
- `main.tscn` mit Boden und Schiessbahn (Node2D mit `_draw()`).
- `player.tscn` (CharacterBody2D): läuft mit 120 px/s und schaut immer zur Maus.
  - Zeichnung von oben: Schatten, Stiefel, die beim Laufen pendeln, olivgrüne Schultern, Rucksack, Arme, schwarzes Gewehr nach vorne und Helm.
- Input Map wie in CLAUDE.md anlegen.

## Phase 2 – Schiessen
- Feuerrate ca. 9 Schuss pro Sekunde, solange `shoot` gehalten wird, mit leichter Streuung (± 0,025 rad).
- Geschoss mit 1100 px/s, als kurzer hellgelber Leuchtstreifen gezeichnet. Kollision per Raycast pro Frame, damit nichts durchtunnelt.
- Mündungsfeuer (kurzer, heller Fleck) und ausgeworfene Messinghülsen, die rechts vom Spieler liegen bleiben.
- Funken beim Einschlag.

## Phase 3 – Gasflaschen und Explosion
- `barrel.tscn`: roter Kreis (Radius 9) mit Verlauf, dunklem Rand, grauem Ventil und Schatten. Ein Treffer reicht.
- `explosion.tscn` an der Position der Flasche:
  - heller Lichtblitz (ca. 0,3 s, Radius ~140, additiv)
  - Feuerball: ca. 34 orange-gelbe Partikel, die schnell abbremsen (0,4–0,8 s)
  - Funken: ca. 46 schnelle, dünne Striche (0,15–0,4 s)
  - Rauch: ca. 16 dunkle Wolken, die leicht verzögert starten, auf Radius 40–66 wachsen, langsam treiben und in 2–3,5 s verblassen
  - Bildschirmwackeln (Camera2D-Offset, klingt schnell ab)
  - dauerhafter Brandfleck am Boden (dunkler Kreisverlauf, Radius ~48)
- **Kettenreaktion:** Explosionsradius R = 120. Flaschen näher als 0,85 · R explodieren mit Verzögerung `0,06 s + Abstand / 900`.
- Achtung: Neue Explosionen während einer Explosion in eine Warteschlange legen und erst nach dem Durchlauf auslösen, nicht in die Liste schreiben, über die gerade iteriert wird.

## Phase 4 – Zerstörbare Kiste (Kernstück)
- `crate.tscn`: Raster aus **8 × 8 Zellen à 11 px**. Jede Zelle hat `hp = 1.0` und `alive`.
- Aussehen: Randzellen dunkler (Rahmen), innen Bretter in waagerechten Zweierreihen mit leicht unterschiedlichem Braunton, feine Maserung, diagonale Streben (Zellen mit i == j oder i == 7 − j) dunkler. Schatten nach rechts unten. Freigelegte Kanten bekommen eine helle Linie (frisches Holz).
- **Schaden durch Explosion:** Für jede lebende Zelle in Reichweite R:
  1. `dmg = (1 - abstand / R) * 2.4`
  2. **Abschattung:** Vom Explosionspunkt zur Zellmitte in Schritten von 3 px abtasten und die Anzahl *verschiedener* lebender Zellen dazwischen zählen. `dmg *= 0.42 ^ anzahl`
  3. Erst alle Schäden berechnen, **dann** anwenden, damit die Reihenfolge keine Rolle spielt.
  4. `hp -= dmg`. Bei `hp <= 0` stirbt die Zelle und erzeugt 3 Splitter.
- **Schaden durch Geschoss:** Die getroffene Zelle verliert 0,34 hp und erzeugt 1 Splitter (3, wenn sie zerstört wird), plus Funken.
- Beschädigte Zellen werden etwas dunkler gezeichnet.
- Ergebnis: Eine Explosion seitlich der Kiste frisst diese Seite auf, die Rückseite bleibt stehen.

## Phase 5 – Holzsplitter
- Splitter als schlanke Rechtecke (5–14 × 1,6–3 px) in Holztönen mit heller Oberkante.
- Fliegen vom Explosionspunkt weg (Streuung ± 0,9 rad, Tempo `150 + dmg * 70`, zufällig 40–120 %), drehen sich und haben eine Höhe `z` mit Schwerkraft (420): Sie fliegen hoch, prallen ab und rutschen aus.
- In der Luft mit Schatten, der mit der Höhe versetzt ist.
- Liegen sie still, werden sie in eine **Bodenschicht eingebrannt** (z. B. ein `SubViewport` oder ein `Image`, das als Textur unter allem liegt) und aus der Simulation entfernt. Brandflecken und Hülsen kommen in dieselbe Schicht.
- Alle fliegenden Splitter in **einem** Node mit `_draw()` zeichnen, nicht ein Node pro Splitter.

## Phase 6 – Bedienung
- Oben links ein Titel „Schiessstand“, oben rechts eine kleine Steuerungshilfe.
- Unten zwei runde Knöpfe: **„Neu aufbauen“** (alles zurücksetzen, auch Taste R) und **„Flasche setzen“** (Umschalter: Klick setzt eine Flasche statt zu schiessen, auch rechte Maustaste).
- Optional für das Handy: virtueller Joystick im Bereich der Schiessbahn, Tippen und Halten oben schiesst.

## Fertig, wenn
- [ ] Das Projekt lädt ohne Fehler und Warnungen (`godot --headless --path . --quit`).
- [ ] Ein Schuss auf die rechte Flaschengruppe löst die Kette aus, die Flasche an der Kiste geht mit hoch, und die rechte Kistenseite ist danach offen, die linke steht noch.
- [ ] Rauch, Funken, Brandflecken und liegende Splitter sind sichtbar.
- [ ] „Neu aufbauen“ stellt den Anfangszustand wieder her.
- [ ] Bei mehreren Explosionen hintereinander bleibt es flüssig (> 50 FPS).

Wenn alles läuft, schlag mir drei sinnvolle nächste Schritte vor (z. B. Sounds, echte Sprites, Gegner).
