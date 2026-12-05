extends Node
## Globale Signale und Einstellungen (Autoload "Game").
## Szenen kommunizieren über diese Signale statt über harte Node-Pfade.

## Spielfeld (Viewport-Koordinaten).
const FIELD_SIZE: Vector2 = Vector2(960, 540)
## Spieler darf sich in diesem y-Bereich bewegen (ganzer Bildschirm).
const PLAYER_MIN_Y: float = 12.0
const PLAYER_MAX_Y: float = 528.0

## Alles zurücksetzen (Taste R / Knopf "Neu aufbauen").
@warning_ignore("unused_signal")
signal reset_requested

## Ein Schuss wurde abgegeben (Startpunkt, normierte Richtung).
@warning_ignore("unused_signal")
signal bullet_fired(origin: Vector2, direction: Vector2)

## Eine Hülse wird ausgeworfen (Startpunkt, Auswurfrichtung).
@warning_ignore("unused_signal")
signal casing_ejected(origin: Vector2, direction: Vector2)

## Funken an einer Stelle (Position, Hauptrichtung, Anzahl).
@warning_ignore("unused_signal")
signal sparks_requested(pos: Vector2, direction: Vector2, count: int)

## Bildschirmwackeln (Stärke in Pixeln).
@warning_ignore("unused_signal")
signal shake_requested(amount: float)

## Bodenschicht: dauerhaft ein schlankes Rechteck einbrennen (Splitter, Hülsen).
@warning_ignore("unused_signal")
signal stamp_rect_requested(center: Vector2, size: Vector2, angle: float, color: Color, edge_color: Color)

## Bodenschicht: dauerhaft einen Brandfleck einbrennen.
@warning_ignore("unused_signal")
signal stamp_scorch_requested(pos: Vector2, radius: float)

## Eine Flasche soll explodieren (Position). Die Hauptszene erzeugt die Explosion.
@warning_ignore("unused_signal")
signal explosion_requested(pos: Vector2)

## Eine Explosion ist passiert (Position, Radius). Für Schaden an Kiste usw.
@warning_ignore("unused_signal")
signal explosion_happened(pos: Vector2, radius: float)

## Explosionsradius R.
var explosion_radius: float = 120.0

## Holzsplitter erzeugen (Startpunkt, Punkt von dem sie wegfliegen, Anzahl, Schaden).
@warning_ignore("unused_signal")
signal splinters_requested(pos: Vector2, source: Vector2, count: int, damage: float)

## Modus "Flasche setzen" wurde umgeschaltet.
@warning_ignore("unused_signal")
signal place_mode_changed(enabled: bool)

## Eine Flasche an dieser Weltposition aufstellen.
@warning_ignore("unused_signal")
signal barrel_place_requested(pos: Vector2)

## Klick setzt eine Flasche statt zu schiessen.
var place_mode: bool = false:
	set(value):
		if value != place_mode:
			place_mode = value
			place_mode_changed.emit(value)

## Touch-Steuerung (Handy): virtueller Joystick und Zielen per Finger.
var touch_move: Vector2 = Vector2.ZERO
var touch_aim_active: bool = false
var touch_aim: Vector2 = Vector2.ZERO
var touch_fire: bool = false

# --- Spielrunde: Punkte und Zeitlimit -------------------------------------

## Punktestand hat sich geändert.
@warning_ignore("unused_signal")
signal score_changed(score: int)
## Punkte-Einblendung an einer Stelle (+10 usw.).
@warning_ignore("unused_signal")
signal score_popup(pos: Vector2, text: String)
## Runde gestartet / beendet.
@warning_ignore("unused_signal")
signal round_started
@warning_ignore("unused_signal")
signal round_over(score: int)
## Eine Hülse ist das erste Mal auf dem Boden aufgekommen (für Sound).
@warning_ignore("unused_signal")
signal casing_landed(pos: Vector2)
## Ein Pappkamerad wurde getroffen oder taucht auf (für Sound).
@warning_ignore("unused_signal")
signal target_hit(pos: Vector2)
@warning_ignore("unused_signal")
signal target_popped(pos: Vector2)

## Länge einer Runde in Sekunden.
var round_length: float = 60.0
var score: int = 0
var time_left: float = 0.0
var round_active: bool = false
var best_score: int = 0


func _ready() -> void:
	reset_requested.connect(start_round)


func start_round() -> void:
	score = 0
	time_left = round_length
	round_active = true
	score_changed.emit(score)
	round_started.emit()


func add_score(points: int, pos: Vector2) -> void:
	if not round_active:
		return
	score += points
	score_changed.emit(score)
	score_popup.emit(pos, "+%d" % points)


func _process(delta: float) -> void:
	if not round_active:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		round_active = false
		best_score = maxi(best_score, score)
		round_over.emit(score)

# --- Munition ---------------------------------------------------------------

## Nachladen beginnt / ist fertig / leeres Magazin fällt (für Sound und Anzeige).
@warning_ignore("unused_signal")
signal reload_started
@warning_ignore("unused_signal")
signal reload_finished
@warning_ignore("unused_signal")
signal mag_dropped(pos: Vector2)

## Vom Spieler gesetzt, vom HUD angezeigt.
var ammo: int = 20
var magazine_size: int = 20
## 0..1 während des Nachladens, sonst -1.
var reload_progress: float = -1.0
