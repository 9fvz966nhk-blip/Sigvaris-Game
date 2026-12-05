class_name Hud
extends CanvasLayer
## Bedienoberfläche: Titel, Steuerungshilfe, zwei runde Knöpfe und
## Touch-Steuerung fürs Handy (Joystick in der Schiessbahn, oben tippen = schiessen).

@export var button_size: float = 78.0
@export var button_color: Color = Color(0.16, 0.17, 0.17, 0.85)
@export var accent_color: Color = Color(0.85, 0.22, 0.17, 0.95)
## Ab dieser Welt-y gilt ein Finger als Joystick (Schiessbahn).
@export var joystick_zone_y: float = 440.0
@export var joystick_radius: float = 44.0

var _reset_button: Button
var _place_button: Button
var _overlay: Control
var _status: Label
var _banner: Label
var _ammo_box: Control
## Finger-Index -> "move" oder "aim"
var _touches: Dictionary = {}
var _joy_center: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO


func _ready() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var title: Label = Label.new()
	title.text = "Schiessstand"
	title.position = Vector2(12, 8)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.12, 0.12, 0.12))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)

	_status = Label.new()
	_status.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_status.offset_left = -220
	_status.offset_right = 220
	_status.offset_top = 10
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_status)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -300
	_banner.offset_right = 300
	_banner.offset_top = -60
	_banner.offset_bottom = 60
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 30)
	_banner.add_theme_color_override("font_color", Color.WHITE)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	root.add_child(_banner)
	Game.round_over.connect(_on_round_over)
	Game.round_started.connect(func() -> void: _banner.visible = false)

	var help: Label = Label.new()
	help.text = "W/S  zum Fadenkreuz / zurück\nA/D  seitwärts\nMaus  zielen\nLinks  schiessen\nRechts  Flasche\nR  neue Runde\nKopf 25 · Körper 10"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help.offset_left = -260
	help.offset_right = -10
	help.offset_top = 10
	help.add_theme_font_size_override("font_size", 11)
	help.add_theme_color_override("font_color", Color(0.15, 0.15, 0.15, 0.75))
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(help)

	var bar: HBoxContainer = HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.offset_left = -button_size * 2.0 - 28 - 16
	bar.offset_right = -16
	bar.offset_top = -button_size - 14
	bar.offset_bottom = -14
	bar.add_theme_constant_override("separation", 28)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)

	_reset_button = _make_round_button("Neu\naufbauen", false)
	_reset_button.pressed.connect(func() -> void: Game.reset_requested.emit())
	bar.add_child(_reset_button)
	_place_button = _make_round_button("Flasche\nsetzen", true)
	_place_button.toggled.connect(func(on: bool) -> void: Game.place_mode = on)
	bar.add_child(_place_button)
	Game.place_mode_changed.connect(func(on: bool) -> void: _place_button.set_pressed_no_signal(on))

	_ammo_box = Control.new()
	_ammo_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_ammo_box.offset_left = 16
	_ammo_box.offset_top = -64
	_ammo_box.offset_right = 260
	_ammo_box.offset_bottom = -14
	_ammo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_box.draw.connect(_draw_ammo)
	root.add_child(_ammo_box)

	_set_crosshair_cursor()

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	root.add_child(_overlay)


func _process(_delta: float) -> void:
	_status.text = "Punkte %d     Zeit %d     Rekord %d" % [Game.score, ceili(Game.time_left), Game.best_score]
	_ammo_box.queue_redraw()


## Munitionsanzeige unten links: Patronen als Striche, beim Nachladen Balken.
func _draw_ammo() -> void:
	var font: Font = ThemeDB.fallback_font
	var box: Control = _ammo_box
	box.draw_rect(Rect2(0, 0, 244, 50), Color(0.12, 0.13, 0.13, 0.75))
	if Game.reload_progress >= 0.0:
		box.draw_string(font, Vector2(12, 21), "NACHLADEN …", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.8, 0.3))
		box.draw_rect(Rect2(12, 30, 220, 9), Color(1, 1, 1, 0.15))
		box.draw_rect(Rect2(12, 30, 220 * Game.reload_progress, 9), Color(1.0, 0.8, 0.3))
		return
	box.draw_string(font, Vector2(12, 21), "%d / %d" % [Game.ammo, Game.magazine_size], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	var w: float = 220.0 / float(maxi(Game.magazine_size, 1))
	for i: int in Game.magazine_size:
		var full: bool = i < Game.ammo
		var col: Color = Color(0.95, 0.78, 0.35) if full else Color(1, 1, 1, 0.12)
		if full and Game.ammo <= 5:
			col = Color(1.0, 0.4, 0.3)
		box.draw_rect(Rect2(12 + i * w, 28, w - 2.0, 14), col)


func _on_round_over(final_score: int) -> void:
	var best: String = "Neuer Rekord!" if final_score >= Game.best_score and final_score > 0 else "Rekord: %d" % Game.best_score
	_banner.text = "Zeit um!  %d Punkte\n%s\nR oder „Neu aufbauen“ für die nächste Runde" % [final_score, best]
	_banner.visible = true


## Fadenkreuz als Mauszeiger (wird per Code gezeichnet).
func _set_crosshair_cursor() -> void:
	var size: int = 48
	var c: float = size * 0.5
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var red: Color = Color(1.0, 0.22, 0.15)
	for y: int in size:
		for x: int in size:
			var p: Vector2 = Vector2(x + 0.5 - c, y + 0.5 - c)
			var d: float = p.length()
			var col: Color = Color(0, 0, 0, 0)
			var ring: float = absf(d - 13.0)
			var on_cross: bool = (absf(p.x) < 1.0 and absf(p.y) > 6.0 and absf(p.y) < 21.0) \
				or (absf(p.y) < 1.0 and absf(p.x) > 6.0 and absf(p.x) < 21.0)
			# dunkle Kontur für Kontrast auf hellem Boden
			if ring < 2.6 or on_cross or d < 2.6:
				col = Color(0, 0, 0, 0.55)
			if ring < 1.2 or d < 1.6:
				col = red
			if (absf(p.x) < 0.6 and absf(p.y) > 6.5 and absf(p.y) < 20.5) or (absf(p.y) < 0.6 and absf(p.x) > 6.5 and absf(p.x) < 20.5):
				col = red
			img.set_pixel(x, y, col)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2(c, c))


func _make_round_button(label: String, toggle: bool) -> Button:
	var b: Button = Button.new()
	b.text = label
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(button_size, button_size)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _round_style(button_color))
	b.add_theme_stylebox_override("hover", _round_style(button_color.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", _round_style(accent_color))
	b.add_theme_stylebox_override("hover_pressed", _round_style(accent_color.lightened(0.1)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _round_style(col: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(button_size * 0.5))
	s.border_color = Color(1, 1, 1, 0.25)
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 3
	s.shadow_offset = Vector2(2, 3)
	return s


func _over_button(screen_pos: Vector2) -> bool:
	return _reset_button.get_global_rect().has_point(screen_pos) \
		or _place_button.get_global_rect().has_point(screen_pos)


func _to_world(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			if _over_button(t.position):
				return
			var world: Vector2 = _to_world(t.position)
			if world.y >= joystick_zone_y:
				_touches[t.index] = "move"
				_joy_center = t.position
				_joy_knob = t.position
			elif Game.place_mode:
				Game.barrel_place_requested.emit(world)
			else:
				_touches[t.index] = "aim"
				Game.touch_aim_active = true
				Game.touch_aim = world
				Game.touch_fire = true
		elif _touches.has(t.index):
			var role: String = _touches[t.index]
			_touches.erase(t.index)
			if role == "move":
				Game.touch_move = Vector2.ZERO
			else:
				Game.touch_fire = false
				Game.touch_aim_active = false
		_overlay.queue_redraw()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if not _touches.has(d.index):
			return
		if _touches[d.index] == "move":
			var off: Vector2 = (d.position - _joy_center).limit_length(joystick_radius)
			_joy_knob = _joy_center + off
			Game.touch_move = off / joystick_radius
			_overlay.queue_redraw()
		else:
			Game.touch_aim = _to_world(d.position)


func _draw_overlay() -> void:
	if not _touches.values().has("move"):
		return
	_overlay.draw_circle(_joy_center, joystick_radius, Color(0, 0, 0, 0.12))
	_overlay.draw_circle(_joy_center, joystick_radius, Color(0, 0, 0, 0.3), false, 2.0)
	_overlay.draw_circle(_joy_knob, 18.0, Color(0.1, 0.1, 0.1, 0.45))
