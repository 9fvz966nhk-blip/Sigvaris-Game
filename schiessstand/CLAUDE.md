# Projekt: Schiessstand (Godot 4)

Top-down-2D-Shooter-Prototyp: Ein Soldat schiesst auf rote Gasflaschen. Sie explodieren in Kettenreaktion und reissen nur die zugewandte Seite einer Holzkiste weg.

## Technik
- Engine: **Godot 4.7** (Standard-Version, keine .NET-Version)
- Sprache: **GDScript** mit statischen Typen (`var x: float`, `func f() -> void`)
- Renderer: **Compatibility** (schwache integrierte Grafik, Laptop mit 16 GB RAM)
- Partikel: **CPUParticles2D** statt GPUParticles2D (passt besser zum Compatibility-Renderer)
- Grafik: zuerst ohne Bilddateien, alles mit `_draw()` und einfachen Formen. Sprites kommen später.

## Ordnerstruktur
```
res://
  scenes/      main.tscn, player.tscn, barrel.tscn, crate.tscn, explosion.tscn
  scripts/     ein Skript pro Szene, gleicher Name (player.gd …)
  autoload/    game.gd (globale Signale, Einstellungen)
  assets/      später: Sprites, Sounds
```

## Regeln für Code
- Ein Skript pro Szene, `class_name` für wiederverwendbare Typen.
- Kommunikation über **Signale**, nicht über harte Pfade wie `get_node("../../X")`.
- Einstellbare Werte als `@export` mit sinnvollen Standardwerten.
- Kommentare und Namen von Exporten auf Deutsch sind ok, Bezeichner im Code auf Englisch.
- Keine Pakete oder Addons aus dem Internet ohne Rückfrage.
- Leistung: maximal ca. 600 fliegende Splitter. Liegende Splitter nicht mehr einzeln simulieren.

## Eingabe (Input Map in project.godot)
- `move_up/down/left/right`: W A S D und Pfeiltasten
- `shoot`: linke Maustaste
- `place_barrel`: rechte Maustaste
- `reset`: R

## Prüfen nach jeder Änderung
1. Projekt ohne Fehler laden: `godot --headless --path . --quit`
   (Liegt `godot` nicht im PATH, frage nach dem Pfad zur Godot-.exe.)
2. Fehler- und Warnungsausgabe lesen und beheben, bevor du fertig meldest.
3. Kurz sagen, was ich in Godot mit F5 ausprobieren soll.

## Arbeitsweise
- In kleinen Schritten arbeiten (siehe PROMPT.md, Phasen), nach jeder Phase lauffähig.
- Bei Unklarheit lieber kurz nachfragen als raten.
- Antworten auf Deutsch.
