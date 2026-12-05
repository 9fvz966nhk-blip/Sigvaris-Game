class_name Projectiles
extends Node2D
## Laserstrahlen: Jeder Schuss trifft sofort per Raycast bis zum ersten
## Hindernis. Der Strahl leuchtet kurz nach.
## Ziele sind Physik-Körper (Flaschen) und Nodes in der Gruppe
## "ray_targets" mit der Methode ray_hit(from, to) -> Dictionary (Kiste, Pappkameraden).

## Maximale Reichweite des Lasers in Pixeln.
@export var max_range: float = 1400.0
## Wie lange ein Strahl nachleuchtet (Sekunden).
@export var beam_time: float = 0.12
@export var beam_color: Color = Color(1.0, 0.18, 0.12)
@export var core_color: Color = Color(1.0, 0.92, 0.88)

var _beams: Array[Dictionary] = []


func _ready() -> void:
	Game.bullet_fired.connect(_on_bullet_fired)
	Game.reset_requested.connect(func() -> void: _beams.clear(); queue_redraw())


func _on_bullet_fired(origin: Vector2, direction: Vector2) -> void:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var end: Vector2 = _trace(space, origin, origin + direction * max_range, direction)
	var hit: bool = end != Vector2.INF
	if not hit:
		end = origin + direction * max_range
	_beams.append({"from": origin, "to": end, "life": beam_time, "hit": hit})
	queue_redraw()


func _process(delta: float) -> void:
	if _beams.is_empty():
		return
	var keep: Array[Dictionary] = []
	for b: Dictionary in _beams:
		b.life -= delta
		if b.life > 0.0:
			keep.append(b)
	_beams = keep
	queue_redraw()


## Gibt den Trefferpunkt zurück oder Vector2.INF, wenn nichts getroffen wurde.
func _trace(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2, dir: Vector2) -> Vector2:
	var best_dist: float = INF
	var best_pos: Vector2 = Vector2.INF
	var best_target: Object = null
	var best_data: Dictionary = {}

	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to)
	query.collide_with_areas = true
	query.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		best_dist = from.distance_to(hit.position)
		best_pos = hit.position
		best_target = hit.collider

	for node: Node in get_tree().get_nodes_in_group("ray_targets"):
		var res: Dictionary = node.call("ray_hit", from, to)
		if not res.is_empty():
			var d: float = from.distance_to(res.position)
			if d < best_dist:
				best_dist = d
				best_pos = res.position
				best_target = node
				best_data = res

	if best_target == null:
		return Vector2.INF
	if best_target.has_method("take_bullet"):
		best_target.call("take_bullet", best_pos, dir, best_data)
	else:
		Game.sparks_requested.emit(best_pos, -dir, 6)
	return best_pos


func _draw() -> void:
	var soft: Texture2D = Explosion.soft_texture()
	for b: Dictionary in _beams:
		var k: float = clampf(b.life / beam_time * 1.8, 0.0, 1.0)  # bleibt erst hell, dann ausblenden
		var a: Vector2 = b.from
		var e: Vector2 = b.to
		draw_line(a, e, Color(beam_color, 0.18 * k), 10.0 * k + 3.0)
		draw_line(a, e, Color(beam_color, 0.95 * k), 3.6)
		draw_line(a, e, Color(core_color, k), 1.4)
		# Leuchtpunkt an der Mündung und am Einschlag
		var r: float = 10.0 * k + 4.0
		draw_texture_rect(soft, Rect2(a - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(beam_color, 0.8 * k))
		if b.hit:
			var r2: float = 14.0 * k + 5.0
			draw_texture_rect(soft, Rect2(e - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(beam_color.lightened(0.3), k))
