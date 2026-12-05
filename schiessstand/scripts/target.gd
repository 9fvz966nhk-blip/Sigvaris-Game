class_name Target
extends Node2D
## Pappkamerad: klappt hoch, steht eine Weile und klappt wieder weg.
## Getroffen fällt er nach hinten um. Kopf gibt mehr Punkte als Körper.

@export var points_body: int = 10
@export var points_head: int = 25
@export var points_blast: int = 15
## Wie lange er stehen bleibt (zufällig zwischen min und max).
@export var stand_time_min: float = 2.2
@export var stand_time_max: float = 3.8
@export var raise_speed: float = 5.0

enum State { RISING, STANDING, LOWERING, FALLING }

var state: State = State.RISING
## 0 = flach am Boden, 1 = aufrecht
var raise: float = 0.0
var _timer: float = 0.0
var _fall_dir: float = 1.0

const BOARD: Color = Color(0.80, 0.67, 0.47)
const BOARD_DARK: Color = Color(0.62, 0.5, 0.33)
const INK: Color = Color(0.16, 0.13, 0.1)
const STAKE: Color = Color(0.45, 0.31, 0.17)
## Abmessungen der Silhouette (Pixel, aufrecht)
const BODY_W: float = 22.0
const BODY_BOTTOM: float = 6.0
const BODY_TOP: float = 27.0
const HEAD_Y: float = 34.0
const HEAD_R: float = 6.5


func _ready() -> void:
	add_to_group("ray_targets")
	add_to_group("targets")
	_timer = randf_range(stand_time_min, stand_time_max)
	Game.explosion_happened.connect(_on_explosion)
	Game.target_popped.emit(global_position)


func is_up() -> bool:
	return state == State.STANDING or (state == State.RISING and raise > 0.5)


func _process(delta: float) -> void:
	match state:
		State.RISING:
			raise = minf(raise + delta * raise_speed, 1.0)
			if raise >= 1.0:
				state = State.STANDING
		State.STANDING:
			_timer -= delta
			if _timer <= 0.0:
				state = State.LOWERING
		State.LOWERING:
			raise -= delta * raise_speed * 0.7
			if raise <= 0.0:
				queue_free()
		State.FALLING:
			raise -= delta * 3.0
			if raise <= -0.6:
				queue_free()
	queue_redraw()


## Für Geschosse: trifft die Strecke Kopf oder Körper (Bildschirmkoordinaten)?
func ray_hit(from: Vector2, to: Vector2) -> Dictionary:
	if not is_up():
		return {}
	var a: Vector2 = from - global_position
	var b: Vector2 = to - global_position
	var box: Rect2 = Rect2(-BODY_W * 0.5 - 2.0, -(HEAD_Y + HEAD_R) * raise, BODY_W + 4.0, (HEAD_Y + HEAD_R) * raise)
	if not box.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(1.0)):
		return {}
	var steps: int = maxi(ceili(a.distance_to(b) / 1.5), 1)
	for k: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(k) / float(steps))
		var zone: String = _zone_at(p)
		if zone != "":
			return {"position": global_position + p, "zone": zone}
	return {}


func _zone_at(p: Vector2) -> String:
	var head: Vector2 = Vector2(0, -HEAD_Y * raise)
	if p.distance_to(head) <= HEAD_R:
		return "head"
	if absf(p.x) <= BODY_W * 0.5 and p.y <= -BODY_BOTTOM * raise and p.y >= -BODY_TOP * raise:
		return "body"
	return ""


func take_bullet(pos: Vector2, dir: Vector2, data: Dictionary) -> void:
	if not is_up():
		return
	var head: bool = data.get("zone", "") == "head"
	Game.add_score(points_head if head else points_body, pos)
	Game.target_hit.emit(pos)
	Game.splinters_requested.emit(pos, pos - dir * 10.0, 2, 0.3)
	_knock_down(signf(dir.x) if absf(dir.x) > 0.1 else 1.0)


func _on_explosion(pos: Vector2, radius: float) -> void:
	if not is_up():
		return
	var d: float = global_position.distance_to(pos)
	if d < radius * 0.8:
		Game.add_score(points_blast, global_position + Vector2(0, -20))
		Game.target_hit.emit(global_position)
		_knock_down(signf(global_position.x - pos.x) if absf(global_position.x - pos.x) > 1.0 else 1.0)


func _knock_down(direction: float) -> void:
	state = State.FALLING
	_fall_dir = direction


func _draw() -> void:
	# Schatten am Boden
	var soft: Texture2D = Explosion.soft_texture()
	var sh: float = maxf(raise, 0.0)
	draw_texture_rect(soft, Rect2(-14.0 + sh * 10.0, -4.0, 28.0 + sh * 14.0, 9.0), false, Color(0, 0, 0, 0.35))
	# Fuss: zwei Pflöcke
	draw_rect(Rect2(-9, -2, 18, 3), STAKE.darkened(0.2))
	if raise <= 0.0:
		return
	# Beim Umfallen kippt die Tafel zur Seite und flacht ab
	var tilt: float = 0.0
	if state == State.FALLING:
		tilt = (1.0 - raise) * 0.9 * _fall_dir
	var r: float = raise
	draw_set_transform(Vector2.ZERO, tilt, Vector2(1.0, 1.0))
	# Pfosten
	draw_line(Vector2(-5, 0), Vector2(-5, -BODY_BOTTOM * r - 2.0), STAKE, 2.0)
	draw_line(Vector2(5, 0), Vector2(5, -BODY_BOTTOM * r - 2.0), STAKE, 2.0)
	# Körper (Schultern abgerundet)
	var shade: Color = BOARD if state != State.FALLING else BOARD.darkened(0.25 * (1.0 - r))
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(-BODY_W * 0.5, -BODY_BOTTOM * r),
		Vector2(BODY_W * 0.5, -BODY_BOTTOM * r),
		Vector2(BODY_W * 0.5, -(BODY_TOP - 4.0) * r),
		Vector2(BODY_W * 0.5 - 4.0, -BODY_TOP * r),
		Vector2(-BODY_W * 0.5 + 4.0, -BODY_TOP * r),
		Vector2(-BODY_W * 0.5, -(BODY_TOP - 4.0) * r),
	])
	draw_colored_polygon(pts, shade)
	# Hals und Kopf
	draw_rect(Rect2(-2.5, -(BODY_TOP + 2.0) * r, 5.0, 3.0 * r), shade)
	draw_set_transform(Vector2(0, -HEAD_Y * r), tilt, Vector2(1.0, r))
	draw_circle(Vector2.ZERO, HEAD_R, shade)
	draw_circle(Vector2.ZERO, HEAD_R, BOARD_DARK, false, 1.0)
	draw_circle(Vector2.ZERO, 2.2, INK, false, 1.0)
	draw_set_transform(Vector2.ZERO, tilt, Vector2(1.0, 1.0))
	# Aufgedruckte Trefferringe auf der Brust
	var c: Vector2 = Vector2(0, -(BODY_BOTTOM + BODY_TOP) * 0.5 * r)
	draw_set_transform(c, tilt, Vector2(1.0, r))
	draw_circle(Vector2.ZERO, 7.5, INK, false, 1.0)
	draw_circle(Vector2.ZERO, 4.5, INK, false, 1.0)
	draw_circle(Vector2.ZERO, 1.6, Color(0.75, 0.15, 0.1))
	draw_set_transform(Vector2.ZERO, tilt, Vector2(1.0, 1.0))
	# Kontur und Lichtkante links
	pts.append(pts[0])
	draw_polyline(pts, BOARD_DARK, 1.0)
	draw_line(pts[0] + Vector2(1, 0), pts[5] + Vector2(1, 0), Color(1, 1, 1, 0.25), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0)
