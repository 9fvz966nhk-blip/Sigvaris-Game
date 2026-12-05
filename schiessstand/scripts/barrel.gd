class_name Barrel
extends StaticBody2D
## Rote Gasflasche von oben. Ein Treffer reicht.

@export var radius: float = 9.0
## Punkte, wenn die Flasche hochgeht.
@export var points: int = 5
## Sichtbare Höhe der Flasche (schräge Ansicht).
@export var height: float = 18.0
## Wie stark Kreise zu Ellipsen gestaucht werden (1 = Draufsicht).
@export var ellipse_ratio: float = 0.55

var exploded: bool = false
## Bereits für eine Kettenreaktion vorgemerkt.
var pending: bool = false


func _ready() -> void:
	add_to_group("barrels")


func take_bullet(pos: Vector2, dir: Vector2, _data: Dictionary) -> void:
	Game.sparks_requested.emit(pos, -dir, 8)
	explode()


func explode() -> void:
	if exploded:
		return
	exploded = true
	Game.add_score(points, global_position + Vector2(0, -24))
	Game.explosion_requested.emit(global_position)
	queue_free()


func _draw() -> void:
	var r: float = radius
	var h: float = height
	var k: float = ellipse_ratio
	# Schatten am Boden nach rechts unten
	var soft: Texture2D = Explosion.soft_texture()
	var sw: float = (r + 5.0) * (1.0 + h * 0.03)
	draw_texture_rect(soft, Rect2(h * 0.45 - sw, 2.0 - (r + 5.0) * k, sw * 2.0, (r + 5.0) * k * 2.0), false, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2(0.0, 0.5), 0.0, Vector2(1.0, k))
	draw_circle(Vector2.ZERO, r + 0.5, Color(0, 0, 0, 0.25))
	# Mantel: senkrechte Streifen, links hell, rechts dunkel
	draw_set_transform(Vector2.ZERO, 0.0)
	var strips: int = 9
	for n: int in strips:
		var x0: float = -r + 2.0 * r * float(n) / float(strips)
		var x1: float = -r + 2.0 * r * float(n + 1) / float(strips)
		var t: float = (float(n) + 0.5) / float(strips)
		var light: float = clampf(1.0 - absf(t - 0.32) * 2.0, 0.0, 1.0)
		var col: Color = Color(0.45, 0.05, 0.04).lerp(Color(0.9, 0.28, 0.22), light)
		var xm: float = (x0 + x1) * 0.5
		var bottom: float = k * sqrt(maxf(r * r - xm * xm, 0.0))
		draw_rect(Rect2(x0, -h, x1 - x0 + 0.3, h + bottom), col)
	# Glanzlicht und dunklerer Fuss
	draw_rect(Rect2(-r * 0.52, -h + 2.0, 1.8, h - 1.0), Color(1, 0.85, 0.8, 0.4))
	draw_rect(Rect2(-r * 0.25, -h + 3.0, 0.8, h - 3.0), Color(1, 1, 1, 0.2))
	draw_rect(Rect2(-r, -3.0, 2.0 * r, 3.0), Color(0, 0, 0, 0.18))
	# Unterkante als halbe Ellipse
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, k))
	draw_arc(Vector2.ZERO, r, 0.0, PI, 16, Color(0.25, 0.03, 0.03), 1.4 / k)
	# Weisser Ring
	draw_set_transform(Vector2(0, -h * 0.35), 0.0, Vector2(1.0, k))
	draw_arc(Vector2.ZERO, r, 0.15, PI - 0.15, 16, Color(1, 1, 1, 0.55), 1.6 / k)
	# Deckel oben mit Verlauf
	draw_set_transform(Vector2(0, -h), 0.0, Vector2(1.0, k))
	var steps: int = 6
	for n: int in steps:
		var t: float = float(n) / float(steps - 1)
		draw_circle(Vector2(-2.0, -2.0) * t, lerpf(r, r * 0.3, t), Color(0.6, 0.08, 0.06).lerp(Color(0.95, 0.4, 0.33), t))
	draw_circle(Vector2.ZERO, r, Color(0.25, 0.03, 0.03), false, 1.4)
	draw_arc(Vector2.ZERO, r - 1.2, PI * 1.05, PI * 1.6, 10, Color(1, 0.8, 0.75, 0.6), 1.2)
	# Ventil
	draw_set_transform(Vector2(0, -h - 2.0), 0.0)
	draw_rect(Rect2(-2.0, 0.0, 4.0, 2.5), Color(0.25, 0.25, 0.26))
	draw_set_transform(Vector2(0, -h - 2.5), 0.0, Vector2(1.0, k))
	draw_circle(Vector2.ZERO, 3.4, Color(0.4, 0.4, 0.42))
	draw_circle(Vector2.ZERO, 3.4, Color(0.15, 0.15, 0.16), false, 1.0)
	draw_line(Vector2(-3.2, 0), Vector2(3.2, 0), Color(0.7, 0.7, 0.72), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0)
