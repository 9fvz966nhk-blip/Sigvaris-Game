# Projekt: Strickhalle (Godot 4)

Leicht 3D (Schrägansicht wie Schiessstand: Boden-Ellipsen 0,55, Höhe nach oben, Objects-Node mit y_sort): Man betreut als Maschinenbetreuer einen Gang mit 20 Rundstrickmaschinen
(10 oben, 10 unten). Störungen beheben, Garn aufstecken, volle Warenboxen leeren und die Ware
zum Warenausgang bringen. Eine Box fasst 20 Stück, danach steht die Maschine, bis sie geleert ist.

## Technik
- Godot 4.7 (Standard, keine .NET-Version), GDScript mit statischen Typen
- Renderer: Compatibility, 1920 × 1080, Stretch canvas_items/expand
- Grafik nur mit `_draw()` und einfachen Formen. Immer die Helfer aus scripts/draw2.gd (`Draw2.rect/line/poly/ellipse/circle/polyline/arc`) statt draw_rect/draw_line/draw_colored_polygon/draw_circle: sie zeichnen mit draw_primitive, das der Compatibility-Renderer bündelt (vorher über 2000 Draw-Calls pro Bild, Ruckeln im PC-Browser; jetzt ca. 300). Texte in machine.gd über `_text()` sammeln (am Ende gezeichnet). Maschinen zeichnen 20× pro Sekunde neu (redraw_interval), nicht jedes Bild
- Web-index.html begrenzt devicePixelRatio auf ca. 2,8 Mio. Pixel (grosse PC-Bildschirme)
- tools/perf.gd: misst Bildrate und Draw-Calls

## Aufbau
- scenes/main.tscn + scripts/main.gd: legt 20 Maschinen an, Schichtzeit, Schwierigkeit, Statistik
- scenes/machine.tscn + scripts/machine.gd (`KnittingMachine`): Zustand RUNNING/FAULT/NO_YARN/BOX_FULL,
  Produktion, Garnvorrat, Warenbox, zufällige Störungen
- scenes/player.tscn + scripts/player.gd (`Worker`): Stricker. Laufen nur auf begehbaren Flächen (Gang, Laufweg unten vor den Regalen, Verbindungen links/rechts; Weg zu den Regalen führt aussen herum), Rollwagen (4 Garnkartons je mit Farbe, Ware 60), Bedienen mit E, Sprechblase `say()`
- scripts/yarn_shelf.gd (`YarnShelf`): ein Regal pro Garnfarbe (Game.YARN_COLORS/NAMES), unterhalb der unteren Reihe (niedrig, man nimmt von oben), nicht breiter als die Reihe. Klick = ein Karton dieser Farbe. Maschine nimmt nur ihre Farbe (machine.yarn_index)
- scripts/mechanic.gd (`Mechanic`): Techniker kommt durch die Werkstatt-Tür an der rechten Wand (unsichtbar, wenn er nicht gebraucht wird). Mechanische Störungen (FAULTS mit "mech", Anteil mechanic_chance) kann nur er beheben, repair_speed 0,5 = doppelte Zeit. Stricker muss hingehen → HUD-Fenster „Techniker rufen“
- Sprechblasen (main.gd _update_bubble): Nutzungsgrad ≤ 90 % „Puh, viel los!“, ≤ 80 % Fluchen mit gezeichneten Wut-Gesichtern (Web-Schrift hat keine Emojis)
- scenes/station.tscn + scripts/station.gd (`Station`): Warenabgabe links (rechts ist frei)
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
