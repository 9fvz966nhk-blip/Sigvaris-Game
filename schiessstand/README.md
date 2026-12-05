# Schiessstand


Top-down-2D-Prototyp (schräge 2,5D-Ansicht) in **Godot 4.7**: Ein Soldat mit Laser-Gewehr schiesst auf Gasflaschen, Pappkameraden und eine zerstörbare Holzkiste. Explosionen lösen Kettenreaktionen aus und reissen nur die zugewandte Seite der Kiste weg.

## Demo ohne Godot (Windows)
1. [**Schiessstand_Windows.zip herunterladen**](https://github.com/9fvz966nhk-blip/Sigvaris-Game/raw/main/downloads/Schiessstand_Windows.zip) und entpacken.
2. `Schiessstand.exe` doppelklicken.
3. Falls Windows warnt („Der Computer wurde durch Windows geschützt“): **Weitere Informationen → Trotzdem ausführen**.

## Starten im Godot-Editor
1. [Godot 4.7](https://godotengine.org/download) (Standard-Version) installieren.
2. Im Projekt-Manager **Importieren** wählen und die Datei `schiessstand/project.godot` öffnen.
3. **F5** drücken.

## Steuerung
| Taste | Aktion |
|---|---|
| W / S | zum Fadenkreuz hin / zurück |
| A / D | seitwärts |
| Maus | Fadenkreuz / zielen |
| Linke Maustaste (halten) | Laser schiessen (nach 20 Schuss wird nachgeladen) |
| Rechte Maustaste | Gasflasche aufstellen |
| R | neue Runde / alles neu aufbauen |

Eine Runde dauert 60 Sekunden. Punkte: Kopf 25, Körper 10, Explosion 15, Gasflasche 5.

## Aufbau
- `scenes/` Szenen (main, player, barrel, crate, explosion, target, hud)
- `scripts/` ein Skript pro Szene
- `autoload/game.gd` globale Signale, Runde, Punkte
- `autoload/sfx.gd` Sounds, werden beim Start per Code erzeugt (keine Audiodateien)

Alles wird mit `_draw()` gezeichnet, es gibt noch keine Bilddateien.
