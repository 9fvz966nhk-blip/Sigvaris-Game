class_name Hud
extends CanvasLayer
## Anzeige: Schichtzeit, Kennzahlen, Maschinenübersicht, Wagen, Hinweise, Meldungen.

@export var max_messages: int = 4
@export var message_life: float = 6.0

## Klick oder Taste auf dem Startbildschirm.
signal start_requested
## Zoom-Knöpfe: Faktor > 0 zoomt, 0 = ganze Halle zeigen.
signal zoom_requested(factor: float)
## Fenster „Techniker rufen“ wurde bestätigt.
signal mechanic_call_requested(machine: KnittingMachine)

var machines: Array[KnittingMachine] = []
var _intro: Control
var _intro_active: bool = false

var _time_label: Label
var _stats_label: Label
var _cart_label: RichTextLabel
var _dialog: PanelContainer
var _dialog_title: Label
var _dialog_text: Label
var _dialog_machine: KnittingMachine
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
	_cart_label = RichTextLabel.new()
	_cart_label.bbcode_enabled = true
	_cart_label.fit_content = true
	_cart_label.scroll_active = false
	_cart_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_cart_label.add_theme_font_size_override("normal_font_size", 20)
	_cart_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cart_label.position = Vector2(24, 16)
	_cart_label.size = Vector2(380, 34)
	bottom.add_child(_cart_label)
	_hint_label = _make_label("", 20, Color(1.0, 0.85, 0.3))
	_hint_label.position = Vector2(480, 18)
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

	_build_mechanic_dialog(root)
	Game.message.connect(add_message)
	set_cart([], 0, 4, 60)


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


var _overview_t: float = 0.0


func _process(delta: float) -> void:
	_overview_t -= delta
	if _overview_t <= 0.0:
		_overview_t = 0.08
		_overview.queue_redraw()
	if _dialog.visible and _dialog_machine != null and (not _dialog_machine.needs_mechanic() or _dialog_machine.mechanic_called):
		_dialog.visible = false
		_dialog_machine = null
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


## yarn: Farbindizes der Garnkartons auf dem Wagen.
func set_cart(yarn: Array, goods: int, yarn_cap: int, goods_cap: int) -> void:
	var chips: String = ""
	for i in yarn_cap:
		if i < yarn.size():
			chips += "[bgcolor=#%s]    [/bgcolor][color=#1a1c21]|[/color]" % Game.yarn_color(int(yarn[i])).to_html(false)
		else:
			chips += "[bgcolor=#3a3e44]    [/bgcolor][color=#1a1c21]|[/color]"
	_cart_label.text = "Wagen:  Garn %s   ·   Ware %d/%d" % [chips, goods, goods_cap]


func _build_mechanic_dialog(root: Control) -> void:
	_dialog = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.13, 0.15, 0.97)
	sb.border_color = Game.COLOR_MECH
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(28)
	_dialog.add_theme_stylebox_override("panel", sb)
	_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dialog.custom_minimum_size = Vector2(620, 0)
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog.visible = false
	root.add_child(_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_dialog.add_child(box)
	_dialog_title = _make_label("", 34, Game.COLOR_MECH)
	_dialog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dialog_title)
	_dialog_text = _make_label("", 24, Color(0.92, 0.93, 0.95))
	_dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dialog_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var call := Button.new()
	call.text = "Techniker rufen"
	call.custom_minimum_size = Vector2(300, 80)
	call.focus_mode = Control.FOCUS_NONE
	call.add_theme_font_size_override("font_size", 30)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.85, 0.42, 0.08)
	csb.set_corner_radius_all(10)
	call.add_theme_stylebox_override("normal", csb)
	var chov := csb.duplicate() as StyleBoxFlat
	chov.bg_color = Color(0.95, 0.52, 0.15)
	call.add_theme_stylebox_override("hover", chov)
	call.add_theme_stylebox_override("pressed", chov)
	call.pressed.connect(func() -> void:
		var m := _dialog_machine
		_dialog.visible = false
		_dialog_machine = null
		if m != null:
			mechanic_call_requested.emit(m))
	row.add_child(call)
	var later := Button.new()
	later.text = "Später"
	later.custom_minimum_size = Vector2(180, 80)
	later.focus_mode = Control.FOCUS_NONE
	later.add_theme_font_size_override("font_size", 26)
	later.pressed.connect(func() -> void:
		_dialog.visible = false
		_dialog_machine = null)
	row.add_child(later)


## Fenster „Techniker rufen“ für eine Maschine mit mechanischer Störung.
func show_mechanic_dialog(m: KnittingMachine) -> void:
	_dialog_machine = m
	_dialog_title.text = "%s: %s" % [m.machine_name(), m.fault_name()]
	_dialog_text.text = "Diese Störung kann nur ein Techniker beheben."
	_dialog.visible = true
	_dialog.reset_size()


func dialog_open() -> bool:
	return _dialog.visible


func close_mechanic_dialog_if_done() -> void:
	if _dialog_machine != null and not _dialog_machine.needs_mechanic():
		_dialog.visible = false
		_dialog_machine = null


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
		Draw2.circle(_overview, c, 13.0, Color(0.05, 0.05, 0.06))
		Draw2.circle(_overview, c, 10.0, color.darkened(0.6) if blink else color)
	# Nummern danach in einem Zug (weniger Draw-Calls)
	for m in machines:
		var idx: int = m.number - 1
		var c := Vector2(20.0 + (idx % 10) * 54.0, 17.0 + (idx / 10) * 36.0)
		_overview.draw_string(font, c + Vector2(15, 6), "%d" % m.number, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.77, 0.8))
