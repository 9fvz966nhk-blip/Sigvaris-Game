class_name Mechanic
extends Node2D
## Techniker: kommt auf Ruf durch die Tür rechts zur Maschine und behebt mechanische Störungen.
## Er braucht doppelt so lang wie der Stricker für eine normale Störung dieser Dauer.

signal job_done(machine: KnittingMachine)

## Laufgeschwindigkeit in px/s.
@export var speed: float = 210.0
## Reparaturtempo (0,5 = doppelte Zeit).
@export var repair_speed: float = 0.5
## Tür zur Werkstatt (rechte Hallenwand), dort verschwindet er.
@export var home: Vector2 = Vector2(1900, 540)

enum Mode { IDLE, WALK, REPAIR }

var mode: Mode = Mode.IDLE
var queue: Array[KnittingMachine] = []
var job: KnittingMachine = null
var _path: Array[Vector2] = []
var _dir: Vector2 = Vector2.LEFT
var _walk: float = 0.0
var _move_amount: float = 0.0
var _tool_anim: float = 0.0

const K := 0.55


func _ready() -> void:
	position = home


## Ruf annehmen. Gibt false zurück, wenn die Maschine schon dran ist.
func call_to(m: KnittingMachine) -> bool:
	if m == job or queue.has(m) or not m.needs_mechanic():
		return false
	m.mechanic_called = true
	queue.append(m)
	if mode == Mode.IDLE or (job == null):
		_next_job()
	return true


func _next_job() -> void:
	job = null
	while not queue.is_empty():
		var m: KnittingMachine = queue.pop_front()
		if m.needs_mechanic():
			job = m
			break
	if job != null:
		_set_path(job.stand_point() + Vector2(22.0, 0.0))
	else:
		_set_path(home)


## Nur im Gang laufen: erst auf Ganghöhe, dann seitwärts, dann zum Ziel.
func _set_path(goal: Vector2) -> void:
	_path.clear()
	var lane: float = 540.0
	if absf(position.x - goal.x) > 60.0:
		_path.append(Vector2(position.x, lane))
		_path.append(Vector2(goal.x, lane))
	_path.append(goal)
	mode = Mode.WALK


func _process(delta: float) -> void:
	var moving: bool = false
	match mode:
		Mode.WALK:
			if _path.is_empty():
				mode = Mode.REPAIR if job != null else Mode.IDLE
			else:
				var to: Vector2 = _path[0] - position
				var step: float = speed * delta
				if to.length() <= step:
					position = _path[0]
					_path.pop_front()
				else:
					position += to.normalized() * step
					_dir = to.normalized()
					moving = true
					_walk += delta * speed / 26.0
		Mode.REPAIR:
			if job == null or not job.needs_mechanic():
				_finish()
			else:
				job.mechanic_working = true
				_dir = Vector2.UP if job.faces_down else Vector2.DOWN
				_tool_anim += delta
				if job.repair(delta * repair_speed):
					_finish()
	_move_amount = move_toward(_move_amount, 1.0 if moving else 0.0, delta * 6.0)
	visible = not (mode == Mode.IDLE and position.distance_to(home) < 2.0)
	queue_redraw()


func _finish() -> void:
	var done: KnittingMachine = job
	if done != null:
		done.mechanic_working = false
		job_done.emit(done)
	_next_job()


func busy() -> bool:
	return job != null


# --- Zeichnen ------------------------------------------------------------------

func _fill_ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a: float = TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	Draw2.poly(self, pts, col)


func _draw() -> void:
	var step: float = sin(_walk) * _move_amount
	var skin := Color(0.88, 0.7, 0.56)
	var suit := Color(0.92, 0.45, 0.1)
	var suit_dark := Color(0.7, 0.32, 0.06)
	var side: float = _dir.x
	_fill_ell(Vector2(6, 2), 14.0, 6.0, Color(0, 0, 0, 0.25))
	var swing := Vector2(_dir.x, _dir.y * K) * 5.0
	var fl: Vector2 = Vector2(-5.0, 0.0) + swing * step
	var fr: Vector2 = Vector2(5.0, 0.0) - swing * step
	Draw2.line(self, Vector2(-5, -22), fl + Vector2(0, -2), suit_dark, 6.0)
	Draw2.line(self, Vector2(5, -22), fr + Vector2(0, -2), suit_dark, 6.0)
	Draw2.rect(self, Rect2(fl.x - 4.0 + side * 2.0, fl.y - 4.0, 8.0, 4.0), Color(0.1, 0.1, 0.1))
	Draw2.rect(self, Rect2(fr.x - 4.0 + side * 2.0, fr.y - 4.0, 8.0, 4.0), Color(0.1, 0.1, 0.1))
	var bob: float = absf(sin(_walk)) * 1.5 * _move_amount
	draw_set_transform(Vector2(0, -bob), 0.0, Vector2.ONE)
	Draw2.rect(self, Rect2(-10.0, -46.0, 20.0, 26.0), suit)
	Draw2.rect(self, Rect2(-10.0, -46.0, 6.0, 26.0), suit.lightened(0.15))
	Draw2.rect(self, Rect2(-10.0, -38.0, 20.0, 3.0), Color(0.85, 0.87, 0.9))  # Reflexstreifen
	# Werkzeugkoffer in der einen Hand, Schlüssel in der anderen
	var box_side: float = -1.0 if side >= 0.0 else 1.0
	Draw2.line(self, Vector2(box_side * 9.0, -42.0), Vector2(box_side * 13.0, -26.0), suit_dark, 5.0)
	Draw2.rect(self, Rect2(box_side * 13.0 - 8.0, -26.0, 16.0, 11.0), Color(0.75, 0.12, 0.1))
	Draw2.rect(self, Rect2(box_side * 13.0 - 4.0, -29.0, 8.0, 3.0), Color(0.2, 0.2, 0.2))
	var wrench_a: float = sin(_tool_anim * 9.0) * 0.6 if mode == Mode.REPAIR else 0.0
	var hand := Vector2(-box_side * 13.0, -30.0) + Vector2(0, -6).rotated(wrench_a)
	Draw2.line(self, Vector2(-box_side * 9.0, -42.0), hand, suit_dark, 5.0)
	Draw2.line(self, hand, hand + Vector2(-box_side * 4.0, -10.0).rotated(wrench_a), Color(0.7, 0.72, 0.75), 3.0)
	Draw2.circle(self, hand, 2.6, skin)
	# Kopf mit Helm
	var head := Vector2(side * 1.5, -54.0)
	Draw2.circle(self, head, 8.0, skin)
	if _dir.y > 0.35:
		Draw2.circle(self, head + Vector2(-3, 0), 1.2, Color(0.15, 0.1, 0.08))
		Draw2.circle(self, head + Vector2(3, 0), 1.2, Color(0.15, 0.1, 0.08))
	elif _dir.y > -0.35:
		Draw2.circle(self, head + Vector2(side * 4.0, 0), 1.2, Color(0.15, 0.1, 0.08))
	var helmet := PackedVector2Array()
	for i in 13:
		var ang: float = PI + PI * i / 12.0
		helmet.append(head + Vector2(0, -2) + Vector2(cos(ang) * 9.0, sin(ang) * 9.0))
	Draw2.poly(self, helmet, Color(1.0, 0.85, 0.1))
	Draw2.rect(self, Rect2(head.x - 10.0, head.y - 4.0, 20.0, 2.5), Color(0.9, 0.75, 0.05))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
