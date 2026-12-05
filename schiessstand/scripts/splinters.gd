class_name Splinters
extends Node2D
## Alle fliegenden Holzsplitter in einem Node. Jeder Splitter hat eine Höhe z
## mit Schwerkraft, prallt ab und rutscht aus. Liegt er still, wird er in die
## Bodenschicht eingebrannt und aus der Simulation entfernt.

@export var gravity: float = 420.0
@export var max_flying: int = 600
## Streuung der Flugrichtung in Radiant (±).
@export var spread: float = 0.9
@export var base_speed: float = 150.0
@export var speed_per_damage: float = 70.0
@export var bounce: float = 0.4
@export var ground_friction: float = 5.0

var _items: Array[Dictionary] = []

const WOOD: Array[Color] = [
	Color(0.64, 0.46, 0.26), Color(0.58, 0.41, 0.22), Color(0.70, 0.52, 0.30),
	Color(0.47, 0.31, 0.16), Color(0.40, 0.26, 0.13),
]


func _ready() -> void:
	Game.splinters_requested.connect(spawn)
	Game.reset_requested.connect(func() -> void: _items.clear(); queue_redraw())


func flying_count() -> int:
	return _items.size()


func spawn(pos: Vector2, source: Vector2, count: int, damage: float) -> void:
	var away: Vector2 = pos - source
	var base_angle: float = away.angle() if away.length_squared() > 0.01 else randf() * TAU
	for k: int in count:
		if _items.size() >= max_flying:
			_bake(_items.pop_front())
		var ang: float = base_angle + randf_range(-spread, spread)
		var spd: float = (base_speed + damage * speed_per_damage) * randf_range(0.4, 1.2)
		var col: Color = WOOD[randi() % WOOD.size()]
		_items.append({
			"pos": pos + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
			"vel": Vector2.from_angle(ang) * spd,
			"z": randf_range(4.0, 14.0), "vz": randf_range(70.0, 200.0),
			"rot": randf() * TAU, "rotv": randf_range(-14.0, 14.0),
			"size": Vector2(randf_range(5.0, 14.0), randf_range(1.6, 3.0)),
			"col": col, "edge": col.lightened(0.35),
		})


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	var keep: Array[Dictionary] = []
	for s: Dictionary in _items:
		s.pos += s.vel * delta
		s.rot += s.rotv * delta
		s.vz -= gravity * delta
		s.z += s.vz * delta
		if s.z <= 0.0:
			s.z = 0.0
			if s.vz < -35.0:
				# Aufprall
				s.vz = -s.vz * bounce
				s.vel *= 0.6
				s.rotv *= 0.5
			else:
				# Ausrutschen
				s.vz = 0.0
				var f: float = exp(-ground_friction * delta)
				s.vel *= f
				s.rotv *= f
				if s.vel.length() < 4.0:
					_bake(s)
					continue
		keep.append(s)
	_items = keep
	queue_redraw()


func _bake(s: Dictionary) -> void:
	Game.stamp_rect_requested.emit(s.pos, s.size, s.rot, s.col, s.edge)


func _draw() -> void:
	# Erst alle Schatten, dann alle Splitter
	for s: Dictionary in _items:
		var z: float = s.z
		var sz: Vector2 = s.size
		draw_set_transform(s.pos + Vector2(1.0, 1.5) + Vector2(z * 0.3, 0.0), s.rot)
		draw_rect(Rect2(-sz * 0.5, sz), Color(0, 0, 0, 0.28 * clampf(1.0 - z / 120.0, 0.25, 1.0)))
	for s: Dictionary in _items:
		var sz: Vector2 = s.size
		var lift: float = s.z
		draw_set_transform(s.pos - Vector2(0.0, lift), s.rot)
		draw_rect(Rect2(-sz * 0.5, sz), s.col)
		draw_rect(Rect2(-sz.x * 0.5, -sz.y * 0.5, sz.x, 0.8), s.edge)
	draw_set_transform(Vector2.ZERO, 0.0)
