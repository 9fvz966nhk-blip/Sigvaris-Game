# Das Sigvaris Spiel (Strickhalle)

Leicht-3D-Spiel in **Godot 4.7**: Du betreust als Maschinenbetreuer einen Gang mit 20 Strickmaschinen (10 oben, 10 unten).
Störungen beheben, Garn aufstecken, volle Warenboxen leeren und die Ware zum Warenausgang bringen.
Bei 20 Stück ist eine Box voll, die Maschine steht, bis du sie leerst. Eine Schicht dauert 8 Minuten.

**Im Browser / auf dem Handy spielen:** https://9fvz966nhk-blip.github.io/Sigvaris-Game/strickhalle/ (Handy quer halten)

## Steuerung
| Eingabe | Aktion |
|---|---|
| Linksklick / Tippen auf den Boden | hinlaufen |
| Linksklick / Tippen auf Maschine, Box, Garnlager, Warenausgang | hinlaufen und automatisch bedienen |
| WASD + E (halten bei Störung) | Alternative mit Tastatur |
| M | Ton an/aus |
| Esc | Pause, R neue Schicht |

## Starten im Godot-Editor
Im Projekt-Manager **Importieren** und `strickhalle/project.godot` öffnen, dann **F5**.

## Aufbau
- `scenes/`, `scripts/` ein Skript pro Szene (main, machine, player, station, hud, floor)
- `assets/sounds/` selbst erzeugte Klänge (`tools/make_sounds.py`)
- `tools/test.gd`, `tools/test_click.gd` automatische Tests
