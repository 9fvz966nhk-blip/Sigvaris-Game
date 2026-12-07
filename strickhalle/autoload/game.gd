extends Node
## Globale Signale und Hilfen für die Strickhalle.

## Meldung für die Meldungsliste im HUD.
signal message(text: String, color: Color)

const COLOR_OK := Color(0.35, 0.85, 0.4)
const COLOR_FAULT := Color(0.95, 0.25, 0.2)
const COLOR_YARN := Color(1.0, 0.8, 0.15)
const COLOR_BOX := Color(0.3, 0.6, 1.0)
const COLOR_MECH := Color(1.0, 0.5, 0.1)


func say(text: String, color: Color = Color.WHITE) -> void:
	message.emit(text, color)


## Garnfarben: jede Maschine strickt mit einer Farbe, jede Farbe hat ein eigenes Regal.
const YARN_COLORS: Array[Color] = [
	Color(0.85, 0.3, 0.3), Color(0.3, 0.5, 0.85), Color(0.95, 0.95, 0.92),
	Color(0.25, 0.25, 0.28), Color(0.4, 0.7, 0.4), Color(0.9, 0.7, 0.3),
	Color(0.6, 0.4, 0.75),
]
const YARN_NAMES: Array[String] = ["Rot", "Blau", "Weiss", "Schwarz", "Grün", "Gelb", "Lila"]


func yarn_color(index: int) -> Color:
	return YARN_COLORS[index % YARN_COLORS.size()]


func yarn_name(index: int) -> String:
	return YARN_NAMES[index % YARN_NAMES.size()]
