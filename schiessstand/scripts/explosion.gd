class_name Explosion
extends Node2D
## Explosion an einer Flasche: Lichtblitz, Feuerball, Funken und Rauch.
## Rauch wird normal gezeichnet (Kind "Smoke"), Feuer additiv (Kind "Fire").
## Löscht sich selbst, wenn alles verblasst ist.

@export var flash_radius: float = 140.0
@export var flash_time: float = 0.3
@export var fire_count: int = 34
@export var spark_count: int = 46
@export var smoke_count: int = 16
@export var scorch_radius: float = 48.0
@export var shake_amount: float = 9.0
## Rauch steigt in der schrägen Ansicht nach oben (Pixel pro Sekunde).
@export var rise_speed: float = 14.0
## Brandfleck liegt am Boden, die Explosion selbst etwas höher.
@export var ground_offset: float = 9.0

var _age: float = 0.0
var _fire: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _smoke: Array[Dictionary] = []

static var _soft: Texture2D

@onready var _smoke_layer: Node2D = $Smoke
@onready var _fire_layer: Node2D = $Fire


static func soft_texture() -> Texture2D:
	if _soft == null:
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_soft = t
	return _soft


func _ready() -> void:
	_smoke_layer.draw.connect(_draw_smoke)
	_fire_layer.draw.connect(_draw_fire)
	for i: int in fire_count:
		var life: float = randf_range(0.4, 0.8)
		_fire.append({
			"pos": Vector2.from_angle(randf() * TAU) * randf_range(0.0, 6.0),
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(60.0, 280.0),
			"life": life, "max": life, "r": randf_range(7.0, 13.0),
		})
	for i: int in spark_count:
		var life: float = randf_range(0.15, 0.4)
		_sparks.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(320.0, 760.0),
			"life": life, "max": life,
		})
	for i: int in smoke_count:
		_smoke.append({
			"pos": Vector2.from_angle(randf() * TAU) * randf_range(0.0, 22.0),
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(6.0, 22.0),
			"delay": randf_range(0.05, 0.3), "age": 0.0,
			"life": randf_range(2.0, 3.5),
			"r0": randf_range(10.0, 18.0), "r1": randf_range(40.0, 66.0),
			"shade": randf_range(0.05, 0.16),
		})
	Game.stamp_scorch_requested.emit(global_position + Vector2(0.0, ground_offset), scorch_radius)
	Game.shake_requested.emit(shake_amount)


func _process(delta: float) -> void:
	_age += delta
	for f: Dictionary in _fire:
		f.life -= delta
		f.vel *= exp(-6.0 * delta)
		f.pos += f.vel * delta
	for s: Dictionary in _sparks:
		s.life -= delta
		s.vel *= exp(-3.0 * delta)
		s.pos += s.vel * delta
	var smoke_alive: bool = false
	for m: Dictionary in _smoke:
		if m.delay > 0.0:
			m.delay -= delta
			smoke_alive = true
			continue
		m.age += delta
		m.vel *= exp(-0.4 * delta)
		m.pos += (m.vel + Vector2(0.0, -rise_speed)) * delta
		if m.age < m.life:
			smoke_alive = true
	_smoke_layer.queue_redraw()
	_fire_layer.queue_redraw()
	if not smoke_alive and _age > 1.0:
		queue_free()


func _draw_fire() -> void:
	var tex: Texture2D = soft_texture()
	# Lichtblitz
	if _age < flash_time:
		var k: float = 1.0 - _age / flash_time
		var r: float = flash_radius * (0.7 + 0.3 * (1.0 - k))
		_fire_layer.draw_texture_rect(tex, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(1.0, 0.85, 0.55, 0.4 * k * k))
	# Feuerball
	for f: Dictionary in _fire:
		if f.life <= 0.0:
			continue
		var t: float = 1.0 - f.life / f.max  # 0 → 1
		var r: float = f.r * (1.0 + t * 1.2)
		var col: Color
		if t < 0.3:
			col = Color(1.0, 0.95, 0.7).lerp(Color(1.0, 0.65, 0.15), t / 0.3)
		else:
			col = Color(1.0, 0.65, 0.15).lerp(Color(0.6, 0.15, 0.05), (t - 0.3) / 0.7)
		col.a = (1.0 - t * t) * 0.85
		var p: Vector2 = f.pos
		_fire_layer.draw_texture_rect(tex, Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), false, col)
	# Funken
	for s: Dictionary in _sparks:
		if s.life <= 0.0:
			continue
		var t: float = s.life / s.max
		var p: Vector2 = s.pos
		var v: Vector2 = s.vel
		_fire_layer.draw_line(p - v * 0.025, p, Color(1.0, 0.8, 0.4, t), 1.2)


func _draw_smoke() -> void:
	var tex: Texture2D = soft_texture()
	for m: Dictionary in _smoke:
		if m.delay > 0.0 or m.age >= m.life:
			continue
		var t: float = m.age / m.life
		var grow: float = 1.0 - pow(1.0 - minf(t * 1.6, 1.0), 3.0)
		var r: float = lerpf(m.r0, m.r1, grow)
		var a: float = minf(m.age / 0.15, 1.0) * (1.0 - t) * 0.62
		var sh: float = m.shade
		var p: Vector2 = m.pos
		_smoke_layer.draw_texture_rect(tex, Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), false, Color(sh, sh, sh, a))
