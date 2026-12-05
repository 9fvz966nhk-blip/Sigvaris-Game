class_name Effects
extends Node2D
## Kleine Effekte in einem Node: Einschlagfunken und fliegende Messinghülsen.
## Gelandete Hülsen werden in die Bodenschicht eingebrannt.

@export var casing_gravity: float = 600.0

var _sparks: Array[Dictionary] = []
var _casings: Array[Dictionary] = []
var _popups: Array[Dictionary] = []

const BRASS: Color = Color(0.85, 0.66, 0.25)
const BRASS_LIGHT: Color = Color(1.0, 0.88, 0.5)


func _ready() -> void:
	Game.sparks_requested.connect(spawn_sparks)
	Game.casing_ejected.connect(_on_casing_ejected)
	Game.score_popup.connect(func(pos: Vector2, text: String) -> void: _popups.append({"pos": pos, "text": text, "life": 1.0}))
	Game.reset_requested.connect(func() -> void: _sparks.clear(); _casings.clear(); _popups.clear(); queue_redraw())


func spawn_sparks(pos: Vector2, direction: Vector2, count: int) -> void:
	var base: float = direction.angle()
	for i: int in count:
		var ang: float = base + randf_range(-1.1, 1.1)
		var life: float = randf_range(0.08, 0.25)
		_sparks.append({
			"pos": pos, "vel": Vector2.from_angle(ang) * randf_range(120.0, 420.0),
			"life": life, "max": life,
		})


func _on_casing_ejected(origin: Vector2, direction: Vector2) -> void:
	var ang: float = direction.angle() + randf_range(-0.35, 0.35)
	_casings.append({
		"pos": origin, "vel": Vector2.from_angle(ang) * randf_range(60.0, 110.0),
		"z": 8.0, "vz": randf_range(60.0, 120.0),
		"rot": randf() * TAU, "rotv": randf_range(-25.0, 25.0),
	})


func _process(delta: float) -> void:
	if _sparks.is_empty() and _casings.is_empty() and _popups.is_empty():
		return
	var live: Array[Dictionary] = []
	for p: Dictionary in _popups:
		p.life -= delta
		p.pos += Vector2(0, -28.0 * delta)
		if p.life > 0.0:
			live.append(p)
	_popups = live
	var keep: Array[Dictionary] = []
	for s: Dictionary in _sparks:
		s.life -= delta
		if s.life > 0.0:
			s.pos += s.vel * delta
			s.vel *= 1.0 - minf(delta * 6.0, 1.0)
			keep.append(s)
	_sparks = keep

	var flying: Array[Dictionary] = []
	for c: Dictionary in _casings:
		c.pos += c.vel * delta
		c.rot += c.rotv * delta
		c.vz -= casing_gravity * delta
		c.z += c.vz * delta
		if c.z <= 0.0:
			c.z = 0.0
			if not c.has("landed"):
				c.landed = true
				Game.casing_landed.emit(c.pos)
			if absf(c.vz) > 50.0:
				c.vz = -c.vz * 0.35
				c.vel *= 0.55
				c.rotv *= 0.6
			else:
				c.vz = 0.0
				c.vel *= 1.0 - minf(delta * 8.0, 1.0)
				c.rotv *= 1.0 - minf(delta * 8.0, 1.0)
				if c.vel.length() < 6.0:
					Game.stamp_rect_requested.emit(c.pos, Vector2(4.5, 1.8), c.rot, BRASS, BRASS_LIGHT)
					continue
		flying.append(c)
	_casings = flying
	queue_redraw()


func _draw() -> void:
	for c: Dictionary in _casings:
		var z: float = c.z
		draw_set_transform(c.pos + Vector2(1.0, 1.5), c.rot)
		draw_rect(Rect2(-2.25, -0.9, 4.5, 1.8), Color(0, 0, 0, 0.25))
		draw_set_transform(c.pos - Vector2(0, z), c.rot)
		draw_rect(Rect2(-2.25, -0.9, 4.5, 1.8), BRASS)
		draw_rect(Rect2(-2.25, -0.9, 4.5, 0.7), BRASS_LIGHT)
	draw_set_transform(Vector2.ZERO, 0.0)
	for s: Dictionary in _sparks:
		var t: float = s.life / s.max
		var v: Vector2 = s.vel
		var p: Vector2 = s.pos
		draw_line(p - v * 0.02, p, Color(1.0, 0.85 * t + 0.15, 0.4 * t, t), 1.4)
	var font: Font = ThemeDB.fallback_font
	for pp: Dictionary in _popups:
		var a: float = clampf(pp.life * 2.0, 0.0, 1.0)
		var at: Vector2 = pp.pos - Vector2(30, 0)
		draw_string_outline(font, at, pp.text, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 15, 4, Color(0, 0, 0, 0.6 * a))
		draw_string(font, at, pp.text, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 15, Color(1.0, 0.9, 0.3, a))
