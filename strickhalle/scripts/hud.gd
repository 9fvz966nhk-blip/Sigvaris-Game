class_name Hud
extends CanvasLayer
## Anzeige: Schichtzeit, Kennzahlen, Maschinenübersicht, Wagen, Hinweise, Meldungen.

@export var max_messages: int = 4
@export var message_life: float = 6.0

## Klick oder Taste auf dem Startbildschirm.
signal start_requested
## Zoom-Knöpfe: Faktor > 0 zoomt, 0 = ganze Halle zeigen.
signal zoom_requested(factor: float)

var machines: Array[KnittingMachine] = []
var _intro: Control
var _intro_active: bool = false

var _time_label: Label
var _stats_label: Label
var _cart_label: Label
var _hint_label: Label
var _messages: VBoxContainer
var _overview: Control
var _overlay: ColorRect
var _overlay_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Leisten gehen immer über die volle Bildschirmbreite (auch Handy quer)
	var top := ColorRect.new()
	top.color = Color(0.1, 0.11, 0.13)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 86
	root.add_child(top)
	var title := _make_label("STRICKHALLE", 30, Color(0.95, 0.78, 0.1))
	title.position = Vector2(24, 8)
	top.add_child(title)
	var sub := _make_label("20 Rundstrickmaschinen · 1 Betreuer", 16, Color(0.7, 0.72, 0.75))
	sub.position = Vector2(26, 50)
	top.add_child(sub)
	_time_label = _make_label("08:00", 40, Color.WHITE)
	_time_label.position = Vector2(420, 14)
	top.add_child(_time_label)

	_overview = Control.new()
	_overview.position = Vector2(620, 8)
	_overview.size = Vector2(560, 70)
	_overview.draw.connect(_draw_overview)
	top.add_child(_overview)

	_stats_label = _make_label("", 18, Color(0.9, 0.92, 0.95))
	_stats_label.position = Vector2(1230, 10)
	top.add_child(_stats_label)

	_add_zoom_buttons(top)

	var bottom := ColorRect.new()
	bottom.color = Color(0.1, 0.11, 0.13)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -64
	root.add_child(bottom)
	_cart_label = _make_label("", 20, Color.WHITE)
	_cart_label.position = Vector2(24, 18)
	bottom.add_child(_cart_label)
	_hint_label = _make_label("", 20, Color(1.0, 0.85, 0.3))
	_hint_label.position = Vector2(420, 18)
	bottom.add_child(_hint_label)
	var legend := _make_label("Klick: hinlaufen und bedienen · Mausrad/2 Finger: Zoom · M Ton · Esc Pause", 15, Color(0.6, 0.62, 0.65))
	legend.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	legend.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	legend.offset_right = -20
	legend.offset_top = -10
	bottom.add_child(legend)

	_messages = VBoxContainer.new()
	_messages.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_messages.offset_left = 196
	_messages.offset_top = -202
	_messages.offset_right = 576
	_messages.offset_bottom = 98
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_messages)

	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.7)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	root.add_child(_overlay)
	_overlay_label = _make_label("", 34, Color.WHITE)
	_overlay_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overlay.add_child(_overlay_label)

	Game.message.connect(add_message)
	set_cart(0, 0, 4, 60)


func _add_zoom_buttons(top: Control) -> void:
	var box := HBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.offset_right = -16
	box.add_theme_constant_override("separation", 10)
	top.add_child(box)
	for spec in [["−", 1.0 / 1.4], ["+", 1.4], ["Alles", 0.0]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(110 if spec[1] == 0.0 else 72, 70)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 30 if spec[1] == 0.0 else 40)
		var f: float = spec[1]
		b.pressed.connect(func() -> void: zoom_requested.emit(f))
		box.add_child(b)


func _process(delta: float) -> void:
	_overview.queue_redraw()
	for child in _messages.get_children():
		var l := child as Label
		var life: float = float(l.get_meta("life")) - delta
		l.set_meta("life", life)
		l.modulate.a = clampf(life, 0.0, 1.0)
		if life <= 0.0:
			l.queue_free()


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func set_time(remaining: float) -> void:
	var s: int = maxi(0, ceili(remaining))
	_time_label.text = "%02d:%02d" % [s / 60, s % 60]
	_time_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if remaining < 30.0 else Color.WHITE)


func set_stats(delivered: int, efficiency: float, running: int, total: int) -> void:
	_stats_label.text = "Geliefert: %d Stück\nNutzungsgrad: %d %%   ·   Laufen: %d/%d" % [delivered, roundi(efficiency * 100.0), running, total]


func set_cart(yarn: int, goods: int, yarn_cap: int, goods_cap: int) -> void:
	_cart_label.text = "Wagen:  Garn %d/%d   ·   Ware %d/%d" % [yarn, yarn_cap, goods, goods_cap]


func set_hint(text: String) -> void:
	_hint_label.text = text


func add_message(text: String, color: Color) -> void:
	var l := _make_label(text, 18, color)
	l.set_meta("life", message_life)
	_messages.add_child(l)
	while _messages.get_child_count() > max_messages:
		var first := _messages.get_child(0)
		_messages.remove_child(first)
		first.queue_free()


func show_overlay(text: String) -> void:
	_overlay_label.text = text
	_overlay.visible = true


## Startbildschirm: Titel blendet ein, danach Anleitung; Klick oder Taste startet.
func show_intro(title: String, subtitle: String, rules: String) -> void:
	_intro = ColorRect.new()
	(_intro as ColorRect).color = Color(0.06, 0.07, 0.09, 0.92)
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_child(0).add_child(_intro)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	_intro.add_child(box)
	var t := _make_label(title, 84, Color(0.95, 0.78, 0.1))
	var st := _make_label(subtitle, 30, Color(0.85, 0.88, 0.92))
	var r := _make_label(rules, 24, Color(0.92, 0.93, 0.95))
	var go := _make_label("Klicken oder Leertaste zum Starten", 26, Color(1.0, 0.85, 0.3))
	for l in [t, st, r, go]:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	t.add_theme_constant_override("outline_size", 10)
	# Einblenden: erst Titel, dann Untertitel, dann Anleitung und Startaufforderung
	for l in [t, st, r, go]:
		(l as Label).modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(t, "modulate:a", 1.0, 1.2)
	tw.tween_property(st, "modulate:a", 1.0, 0.6)
	tw.tween_property(r, "modulate:a", 1.0, 0.6)
	tw.tween_property(go, "modulate:a", 1.0, 0.4)
	tw.tween_callback(func() -> void:
		_intro_active = true
		# Startaufforderung pulsiert sanft
		var pulse := go.create_tween().set_loops()
		pulse.tween_property(go, "modulate:a", 0.45, 0.7)
		pulse.tween_property(go, "modulate:a", 1.0, 0.7))


func _input(event: InputEvent) -> void:
	if _intro == null:
		return
	var start: bool = false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		start = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		start = true
	if not start:
		return
	get_viewport().set_input_as_handled()
	if not _intro_active:
		return  # erst nach dem Einblenden starten
	_intro_active = false
	var node: Control = _intro
	_intro = null
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", 0.0, 0.5)
	tw.tween_callback(node.queue_free)
	start_requested.emit()


func hide_overlay() -> void:
	_overlay.visible = false


func _draw_overview() -> void:
	# Kleine Hallenübersicht: obere und untere Reihe wie in der Halle
	var font: Font = ThemeDB.fallback_font
	for m in machines:
		var idx: int = m.number - 1
		var col: int = idx % 10
		var row: int = idx / 10
		var c := Vector2(20.0 + col * 54.0, 17.0 + row * 36.0)
		var color: Color = m.state_color()
		var blink: bool = m.state != KnittingMachine.State.RUNNING and fmod(Time.get_ticks_msec() / 1000.0, 0.6) > 0.35
		_overview.draw_circle(c, 13.0, Color(0.05, 0.05, 0.06))
		_overview.draw_circle(c, 10.0, color.darkened(0.6) if blink else color)
		_overview.draw_string(font, c + Vector2(15, 6), "%d" % m.number, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.77, 0.8))
