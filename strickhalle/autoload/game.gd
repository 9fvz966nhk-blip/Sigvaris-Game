extends Node
## Globale Signale und Hilfen für die Strickhalle.

## Meldung für die Meldungsliste im HUD.
signal message(text: String, color: Color)

const COLOR_OK := Color(0.35, 0.85, 0.4)
const COLOR_FAULT := Color(0.95, 0.25, 0.2)
const COLOR_YARN := Color(1.0, 0.8, 0.15)
const COLOR_BOX := Color(0.3, 0.6, 1.0)


func say(text: String, color: Color = Color.WHITE) -> void:
	message.emit(text, color)
