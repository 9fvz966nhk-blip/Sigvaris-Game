class_name HallCamera
extends Camera2D
## Kamera: passt die Halle in jede Bildschirmgrösse ein (zentriert) und kann zoomen.
## Zoom: Mausrad, Trackpad, zwei Finger (Pinch) oder HUD-Knöpfe. Verschieben: zwei Finger,
## rechte/mittlere Maustaste ziehen. Im Zoom folgt die Kamera der Figur.

## Weltbereich, über den die Kamera nie hinausschaut (Halle mit Wand).
@export var world_rect: Rect2 = Rect2(0, 86, 1920, 930)
## Bereich, der beim Einpassen ganz sichtbar ist (Maschinen, Lager, Ausgang).
@export var fit_rect: Rect2 = Rect2(20, 140, 1880, 740)
## Bildschirmhöhe der oberen und unteren Leiste (HUD), dort wird nichts von der Halle gebraucht.
@export var hud_top: float = 86.0
@export var hud_bottom: float = 64.0
## Grösster Zoom als Vielfaches der Einpass-Grösse.
@export var max_zoom_factor: float = 3.0
## Faktor pro Mausrad-Schritt bzw. Knopfdruck.
@export var wheel_step: float = 1.15
@export var button_step: float = 1.4
## Rand (Anteil der Sicht), ab dem die Kamera der Figur nachgeht.
@export var follow_margin: float = 0.22

var follow_target: Node2D
var _zoom: float = 1.0
var _fit: float = 1.0
var _touches: Dictionary = {}
var _dragging: bool = false


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	position_smoothing_enabled = false
	get_viewport().size_changed.connect(_on_size_changed)
	_on_size_changed()
	make_current()


func _view_size() -> Vector2:
	return get_viewport_rect().size


## Bildschirmbereich für die Halle (zwischen den HUD-Leisten).
func _game_area() -> Rect2:
	var vs := _view_size()
	return Rect2(0.0, hud_top, vs.x, maxf(100.0, vs.y - hud_top - hud_bottom))


func _on_size_changed() -> void:
	var was_fit: bool = is_equal_approx(_zoom, _fit)
	var a := _game_area()
	_fit = minf(a.size.x / fit_rect.size.x, a.size.y / fit_rect.size.y)
	if was_fit or _zoom < _fit:
		_show_all()
	else:
		_apply()


func _show_all() -> void:
	_zoom = _fit
	var vs := _view_size()
	position = fit_rect.get_center() - (_game_area().get_center() - vs * 0.5) / _zoom
	_apply()


func fit_zoom() -> float:
	return _fit


func current_zoom() -> float:
	return _zoom


## factor > 0: zoomt um diesen Faktor (um die Bildmitte), factor == 0: alles zeigen.
func zoom_by(factor: float, screen_point: Vector2 = Vector2(-1, -1)) -> void:
	if factor <= 0.0:
		_show_all()
		return
	if screen_point.x < 0.0:
		screen_point = _game_area().get_center()
	var vs := _view_size()
	var world_before: Vector2 = position + (screen_point - vs * 0.5) / _zoom
	_zoom = clampf(_zoom * factor, _fit, _fit * max_zoom_factor)
	position = world_before - (screen_point - vs * 0.5) / _zoom
	_apply()


func pan_screen(delta_screen: Vector2) -> void:
	position -= delta_screen / _zoom
	_apply()


## Begrenzt die Kamera auf die Halle; ist die Halle schmaler als die Sicht, wird zentriert.
func _apply() -> void:
	zoom = Vector2(_zoom, _zoom)
	var vs := _view_size()
	var a := _game_area()
	var lo: Vector2 = world_rect.position - (a.position - vs * 0.5) / _zoom
	var hi: Vector2 = world_rect.end - (a.end - vs * 0.5) / _zoom
	var centered: Vector2 = world_rect.get_center() - (a.get_center() - vs * 0.5) / _zoom
	position.x = centered.x if lo.x >= hi.x else clampf(position.x, lo.x, hi.x)
	position.y = centered.y if lo.y >= hi.y else clampf(position.y, lo.y, hi.y)


func _process(_delta: float) -> void:
	if follow_target == null or _zoom <= _fit * 1.01 or not _touches.is_empty() or _dragging:
		return
	# Figur im Bild halten: ausserhalb des Innenbereichs schiebt die Kamera nach
	var vs := _view_size()
	var a := _game_area()
	var p: Vector2 = (follow_target.global_position - position) * _zoom + vs * 0.5
	var inner: Rect2 = a.grow_individual(-a.size.x * follow_margin, -a.size.y * follow_margin,
		-a.size.x * follow_margin, -a.size.y * follow_margin)
	var push := Vector2.ZERO
	if p.x < inner.position.x:
		push.x = p.x - inner.position.x
	elif p.x > inner.end.x:
		push.x = p.x - inner.end.x
	if p.y < inner.position.y:
		push.y = p.y - inner.position.y
	elif p.y > inner.end.y:
		push.y = p.y - inner.end.y
	if push != Vector2.ZERO:
		pan_screen(-push)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(wheel_step, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / wheel_step, mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		pan_screen((event as InputEventMouseMotion).relative)
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		zoom_by(mg.factor, mg.position)
	elif event is InputEventPanGesture:
		pan_screen(-(event as InputEventPanGesture).delta * 8.0)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _touches.has(sd.index):
			return
		if _touches.size() >= 2:
			# Zwei Finger: Abstand = Zoom, Mittelpunkt = Verschieben
			var keys: Array = _touches.keys()
			var other: int = keys[0] if keys[0] != sd.index else keys[1]
			var o: Vector2 = _touches[other]
			var old_p: Vector2 = _touches[sd.index]
			var old_d: float = old_p.distance_to(o)
			var new_d: float = sd.position.distance_to(o)
			var old_mid: Vector2 = (old_p + o) * 0.5
			var new_mid: Vector2 = (sd.position + o) * 0.5
			if old_d > 10.0 and new_d > 10.0:
				zoom_by(new_d / old_d, new_mid)
			pan_screen(new_mid - old_mid)
			get_viewport().set_input_as_handled()
		_touches[sd.index] = sd.position
