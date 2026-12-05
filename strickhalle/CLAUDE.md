# Projekt: Strickhalle (Godot 4)

Leicht 3D (Schrägansicht wie Schiessstand: Boden-Ellipsen 0,55, Höhe nach oben, Objects-Node mit y_sort): Man betreut als Maschinenbetreuer einen Gang mit 20 Rundstrickmaschinen
(10 oben, 10 unten). Störungen beheben, Garn aufstecken, volle Warenboxen leeren und die Ware
zum Warenausgang bringen. Eine Box fasst 20 Stück, danach steht die Maschine, bis sie geleert ist.

## Technik
- Godot 4.7 (Standard, keine .NET-Version), GDScript mit statischen Typen
- Renderer: Compatibility, 1920 × 1080, Stretch canvas_items/expand
- Grafik nur mit `_draw()` und einfachen Formen

## Aufbau
- scenes/main.tscn + scripts/main.gd: legt 20 Maschinen an, Schichtzeit, Schwierigkeit, Statistik
- scenes/machine.tscn + scripts/machine.gd (`KnittingMachine`): Zustand RUNNING/FAULT/NO_YARN/BOX_FULL,
  Produktion, Garnvorrat, Warenbox, zufällige Störungen
- scenes/player.tscn + scripts/player.gd (`Worker`): Laufen, Rollwagen (Garn 4, Ware 60), Bedienen mit E
- scenes/station.tscn + scripts/station.gd (`Station`): Garnlager links, Warenausgang rechts
- scenes/hud.tscn + scripts/hud.gd (`Hud`): Uhr, Kennzahlen, Maschinenübersicht, Hinweise, Meldungen
- scripts/hall_camera.gd (`HallCamera`, Node Camera in main.tscn): passt die Halle in jede Bildschirmgrösse ein (fit_rect, volle Breite auch am Handy quer), Zoom mit Mausrad/zwei Fingern/HUD-Knöpfen (− + Alles), Verschieben mit zwei Fingern oder rechter Maustaste, folgt im Zoom der Figur. HUD-Leisten sind verankert (volle Breite)
- autoload/game.gd: Signal `message`, Farben
- assets/sounds/: selbst erzeugte Klänge (tools/make_sounds.py, nur numpy). knit_loop.wav läuft je Maschine als AudioStreamPlayer2D, Schleife wird im Code gesetzt. M = Ton an/aus
- tools/test_click.gd: Test Maussteuerung (mit --fixed-fps 60)
- tools/test.gd: Funktionstest (`godot --headless --path . -s res://tools/test.gd`)

## Eingabe
- Hauptsteuerung: Point-and-click mit der linken Maustaste (player.gd click_at: Boden = hinlaufen, Maschine/Box/Lager/Ausgang = hinlaufen und automatisch bedienen, Störung wird beim Davorstehen repariert)
- Bewegung läuft in _process (pro Bild) mit weichem Beschleunigen, nicht in _physics_process
- move_up/down/left/right: WASD und Pfeile
- interact: E oder Leertaste (Störung: gedrückt halten)
- Start: Startbildschirm "Das Sigvaris Spiel" (main.gd game_title), Klick oder Taste startet
- pause: Esc oder P, restart: R (nur in Pause oder am Schichtende)

## Regeln
- Kommunikation über Signale, keine Pfade wie `get_node("../../X")`
- Einstellwerte als `@export` (z. B. main.gd: shift_minutes, piece_time, faults_per_minute)
- Kommentare auf Deutsch, Bezeichner auf Englisch. Antworten auf Deutsch.
- Prüfen: `godot --headless --path . --quit` ohne Fehler und Warnungen
