class_name Worker
extends CharacterBody2D
## Maschinenbetreuer mit Rollwagen. Point-and-click mit der Maus (WASD/E geht auch).

signal cart_changed(yarn: int, goods: int)
signal hint_changed(text: String)
signal goods_delivered(count: int)

## Laufgeschwindigkeit in px/s (leerer Wagen).
@export var speed: float = 280.0
## Wie stark ein voller Warenwagen bremst (0 = gar nicht).
@export_range(0.0, 0.9) var load_slowdown: float = 0.3
## Garnkartons auf dem Wagen (ein Karton bestückt eine Maschine).
@export var yarn_capacity: int = 4
## Warenstück auf dem Wagen (drei volle Boxen).
@export var goods_capacity: int = 60
## Reparaturtempo (1 = Zeit wie bei der Störung angegeben).
@export var repair_speed: float = 1.0
## Abstand zur Warenbox, ab dem man bedienen kann.
@export var reach: float = 80.0
## Begehbarer Gang (Fusspunkt des Arbeiters).
@export var hall_rect: Rect2 = Rect2(30, 426, 1860, 228)
## Tiefenwirkung: hoch/runter läuft man etwas langsamer.
@export var depth_speed: float = 0.8

var yarn_packs: int = 0
var goods: int = 0
var facing: float = 0.0

var _walk: float = 0.0
var _dir: Vector2 = Vector2.RIGHT
var _moving: bool = false
var _move_amount: float = 0.0   # 0..1, für weiche Schrittanimation
var _target: Node2D = null
var _last_hint: String = "-"
# Point-and-click
var _has_goal: bool = false
var _goal_pos: Vector2 = Vector2.ZERO
var _goal_node: Node2D = null
var _goal_done: bool = false
var _sfx: AudioStreamPlayer
var _repair_sfx: AudioStreamPlayer
var _repairing_now: bool = false

const CLACK_SOUND: AudioStream = preload("res://assets/sounds/clack.wav")
const FIXED_SOUND: AudioStream = preload("res://assets/sounds/fixed.wav")
const RATCHET_SOUND: AudioStreamWAV = preload("res://assets/sounds/ratchet.wav")


func _ready() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.volume_db = -4.0
	add_child(_sfx)
	var wav: AudioStreamWAV = RATCHET_SOUND
	if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	_repair_sfx = AudioStreamPlayer.new()
	_repair_sfx.stream = wav
	_repair_sfx.volume_db = -8.0
	add_child(_repair_sfx)


func _play(stream: AudioStream) -> void:
	_sfx.stream = stream
	_sfx.play()


## Ein Reparaturschritt mit Werkzeuggeräusch und Ton beim Fertigwerden.
func _repair_step(m: KnittingMachine, delta: float) -> void:
	_repairing_now = true
	if m.repair(delta * repair_speed):
		_play(FIXED_SOUND)


## Mausklick: Boden = hinlaufen, Maschine/Lager/Ausgang = hinlaufen und bedienen.
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		click_at(get_global_mouse_position())
	elif event is InputEventMouseMotion:
		var hover: bool = _object_at(get_global_mouse_position()) != null
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover else Input.CURSOR_ARROW)


func click_at(world: Vector2) -> void:
	var node: Node2D = _object_at(world)
	_goal_node = node
	_goal_done = false
	_has_goal = true
	if node is KnittingMachine:
		_goal_pos = (node as KnittingMachine).stand_point()
	elif node is Station:
		var r: Rect2 = (node as Station).get_rect()
		var x: float = r.end.x + 16.0 if r.get_center().x < hall_rect.get_center().x else r.position.x - 16.0
		_goal_pos = Vector2(x, clampf(world.y, r.position.y + 20.0, r.end.y - 20.0))
	else:
		_goal_pos = world
	_goal_pos = _goal_pos.clamp(hall_rect.position, hall_rect.end)


func _object_at(world: Vector2) -> Node2D:
	for node in get_tree().get_nodes_in_group("machines"):
		if (node as KnittingMachine).hit_test(world):
			return node as Node2D
	for node in get_tree().get_nodes_in_group("stations"):
		if (node as Station).get_rect().has_point(world):
			return node as Node2D
	return null


## Bewegung pro Bild (nicht pro Physik-Takt), damit es auf jedem Bildschirm flüssig läuft.
func _process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var load_factor: float = 1.0 - load_slowdown * float(goods) / float(goods_capacity)
	var want := Vector2.ZERO
	if input.length() > 0.1:
		_has_goal = false
		_goal_node = null
		want = Vector2(input.x, input.y * depth_speed) * speed * load_factor
	elif _has_goal:
		var to: Vector2 = _goal_pos - global_position
		var dist: float = to.length()
		if dist > 2.0:
			# Kurz vor dem Ziel weich abbremsen
			var v: float = minf(speed * load_factor, dist * 8.0)
			want = to / dist * v
		else:
			_has_goal = false
			_face_goal_node()
	# Sanft beschleunigen und bremsen
	velocity = velocity.lerp(want, minf(1.0, delta * 14.0))
	if want == Vector2.ZERO and velocity.length() < 5.0:
		velocity = Vector2.ZERO
	move_and_slide()
	position = position.clamp(hall_rect.position, hall_rect.end)
	var spd: float = velocity.length()
	_moving = spd > 10.0
	_move_amount = move_toward(_move_amount, 1.0 if _moving else 0.0, delta * 6.0)
	if _moving:
		facing = lerp_angle(facing, velocity.angle(), minf(1.0, delta * 12.0))
		_dir = Vector2.from_angle(facing)
		_walk += delta * spd / 26.0
	_repairing_now = false
	_update_target()
	_handle_interaction(delta)
	_handle_goal_action(delta)
	if _repairing_now and not _repair_sfx.playing:
		_repair_sfx.play()
	elif not _repairing_now and _repair_sfx.playing:
		_repair_sfx.stop()
	queue_redraw()


func _face_goal_node() -> void:
	if _goal_node == null:
		return
	var to: Vector2 = _goal_node.global_position - global_position
	if _goal_node is KnittingMachine:
		to = (_goal_node as KnittingMachine).get_service_point() - global_position
	if to.length() > 1.0:
		facing = to.angle()
		_dir = Vector2.from_angle(facing)


## Angeklicktes Objekt bedienen, sobald man davorsteht.
func _handle_goal_action(delta: float) -> void:
	if _goal_node == null or _has_goal or _target != _goal_node:
		return
	if _goal_node is KnittingMachine:
		var m := _goal_node as KnittingMachine
		if m.state == KnittingMachine.State.FAULT:
			_repair_step(m, delta)
			return
		_serve_machine(m)
	elif _goal_node is Station:
		_use_station(_goal_node as Station)
	_goal_node = null


func _update_target() -> void:
	var best: Node2D = null
	var best_d: float = reach
	for node in get_tree().get_nodes_in_group("machines"):
		var m := node as KnittingMachine
		var dist: float = global_position.distance_to(m.get_service_point())
		if dist < best_d:
			best_d = dist
			best = m
	if best == null:
		for node in get_tree().get_nodes_in_group("stations"):
			var s := node as Station
			if s.get_rect().grow(40.0).has_point(global_position):
				best = s
				break
	if best != _target:
		_set_highlight(_target, false)
		_target = best
		_set_highlight(_target, true)


func _set_highlight(node: Node2D, on: bool) -> void:
	if node is KnittingMachine:
		(node as KnittingMachine).highlighted = on
	elif node is Station:
		(node as Station).set_highlight(on)


func _handle_interaction(delta: float) -> void:
	var hint: String = ""
	if _target is KnittingMachine:
		var m := _target as KnittingMachine
		if m.state == KnittingMachine.State.FAULT:
			hint = "%s: %s  –  anklicken oder E halten: beheben  %d %%" % [m.machine_name(), m.fault_name(), roundi(m.repair_fraction() * 100.0)]
			if Input.is_action_pressed("interact"):
				_repair_step(m, delta)
		else:
			hint = _machine_hint(m)
			if Input.is_action_just_pressed("interact"):
				_serve_machine(m)
	elif _target is Station:
		var s := _target as Station
		if s.kind == Station.Kind.YARN_STORE:
			hint = "Garnlager  –  Klick/E: Garnkartons laden (%d/%d)" % [yarn_packs, yarn_capacity]
		else:
			hint = "Warenausgang  –  Klick/E: Ware abliefern (%d Stück auf dem Wagen)" % goods
		if Input.is_action_just_pressed("interact"):
			_use_station(s)
	if hint != _last_hint:
		_last_hint = hint
		hint_changed.emit(hint)


func _use_station(s: Station) -> void:
	if s.kind == Station.Kind.YARN_STORE:
		if yarn_packs < yarn_capacity:
			yarn_packs = yarn_capacity
			_play(CLACK_SOUND)
			cart_changed.emit(yarn_packs, goods)
		else:
			Game.say("Wagen hat schon %d Garnkartons" % yarn_capacity)
	elif goods > 0:
		_play(CLACK_SOUND)
		s.add_goods(goods)
		goods_delivered.emit(goods)
		goods = 0
		cart_changed.emit(yarn_packs, goods)
	else:
		Game.say("Keine Ware auf dem Wagen")


func _machine_hint(m: KnittingMachine) -> String:
	var actions: PackedStringArray = []
	if m.needs_yarn() and yarn_packs > 0:
		actions.append("Garn aufstecken")
	if m.box_count > 0 and goods < goods_capacity:
		actions.append("Ware abholen")
	var info: String = "%s: %s · Garn %d %% · Box %d/%d" % [m.machine_name(), m.state_text(), roundi(m.yarn_fraction() * 100.0), m.box_count, m.box_capacity]
	if actions.is_empty():
		if m.needs_yarn() and yarn_packs == 0:
			return info + "  –  kein Garn auf dem Wagen (Garnlager links)"
		if m.box_count > 0:
			return info + "  –  Wagen voll, erst zum Warenausgang (rechts)"
		return info
	return info + "  –  Klick/E: " + " + ".join(actions)


func _serve_machine(m: KnittingMachine) -> void:
	var did: bool = false
	if m.needs_yarn() and yarn_packs > 0:
		m.refill_yarn()
		yarn_packs -= 1
		did = true
	if m.box_count > 0 and goods < goods_capacity:
		goods += m.take_goods(goods_capacity - goods)
		did = true
	if did:
		_play(CLACK_SOUND)
		cart_changed.emit(yarn_packs, goods)


# --- Zeichnen (Schrägansicht, Fusspunkt = Ursprung) ---------------------------

const K := 0.55


func _fill_ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a: float = TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _box3d(c: Vector2, w: float, dpt: float, h0: float, h1: float, front: Color, top: Color) -> Rect2:
	## Quader: Vorderseite und Deckel. Gibt die Deckfläche zurück.
	var fr := Rect2(c.x - w * 0.5, c.y + dpt * 0.5 - h1, w, h1 - h0)
	var tp := Rect2(c.x - w * 0.5, c.y - dpt * 0.5 - h1, w, dpt)
	draw_rect(fr, front)
	draw_rect(tp, top)
	draw_rect(Rect2(fr.position, Vector2(w, 1.5)), top.lightened(0.2))
	return tp


func _draw() -> void:
	var cart_off := Vector2(_dir.x * 40.0, _dir.y * 26.0)
	_fill_ell(Vector2(8, 2), 15.0, 6.0, Color(0, 0, 0, 0.25))
	_fill_ell(cart_off + Vector2(10, 3), 26.0, 12.0, Color(0, 0, 0, 0.18))
	if _has_goal:
		var g: Vector2 = _goal_pos - global_position
		var pulse: float = 1.0 + 0.15 * sin(Time.get_ticks_msec() / 120.0)
		var pts := PackedVector2Array()
		for i in 25:
			var a: float = TAU * i / 24.0
			pts.append(g + Vector2(cos(a) * 12.0 * pulse, sin(a) * 12.0 * K * pulse))
		draw_polyline(pts, Color(1.0, 0.85, 0.2, 0.9), 2.0)
	var cart_behind: bool = _dir.y < -0.2
	if cart_behind:
		_draw_cart(cart_off)
		_draw_worker()
	else:
		_draw_worker()
		_draw_cart(cart_off)


func _draw_cart(c: Vector2) -> void:
	# Griff zum Arbeiter
	draw_line(c * 0.45 + Vector2(0, -34), c + Vector2(0, -24), Color(0.15, 0.15, 0.17), 3.0)
	# Räder
	for wx in [-18.0, 18.0]:
		_fill_ell(c + Vector2(wx, 6.0), 4.0, 4.0, Color(0.1, 0.1, 0.1))
	# Wagenkasten
	var deck: Rect2 = _box3d(c, 44.0, 22.0, 4.0, 22.0, Color(0.3, 0.33, 0.37), Color(0.5, 0.53, 0.58))
	# Ladung: Garnkartons links, Ware rechts
	for k in yarn_packs:
		var p := Vector2(deck.position.x + 6.0 + (k % 2) * 10.0, deck.position.y + 6.0 + (k / 2) * 10.0)
		var t: Rect2 = _box3d(p + Vector2(4, 4), 10.0, 8.0, 0.0, 9.0, Color(0.62, 0.48, 0.3), Color(0.78, 0.64, 0.44))
		_fill_ell(t.get_center(), 2.5, 1.5, Color(0.95, 0.95, 0.92))
	if goods > 0:
		var h: float = 4.0 + 22.0 * float(goods) / float(goods_capacity)
		var gp := Vector2(deck.end.x - 11.0, deck.get_center().y)
		_box3d(gp, 18.0, 16.0, 0.0, h, Color(0.82, 0.8, 0.76), Color(0.95, 0.94, 0.9))


func _draw_worker() -> void:
	var step: float = sin(_walk) * _move_amount
	var skin := Color(0.92, 0.74, 0.6)
	var suit := Color(0.18, 0.33, 0.6)
	var suit_dark := Color(0.12, 0.23, 0.45)
	var side: float = _dir.x
	var facing_front: bool = _dir.y > 0.35
	var facing_back: bool = _dir.y < -0.35
	# Beine (Schuhe heben sich abwechselnd)
	var lx: float = -5.0
	var rx: float = 5.0
	# Schritt: Fuss pendelt vor/zurück (in Laufrichtung) und hebt sich leicht
	var swing := Vector2(_dir.x, _dir.y * K) * 5.0
	var lift_l: float = maxf(step, 0.0) * 3.0
	var lift_r: float = maxf(-step, 0.0) * 3.0
	var fl: Vector2 = Vector2(lx, 0.0) + swing * step
	var fr: Vector2 = Vector2(rx, 0.0) - swing * step
	draw_line(Vector2(lx, -22.0), fl + Vector2(0, -2.0 - lift_l), suit_dark, 6.0)
	draw_line(Vector2(rx, -22.0), fr + Vector2(0, -2.0 - lift_r), suit_dark, 6.0)
	draw_rect(Rect2(fl.x - 4.0 + side * 2.0, fl.y - 4.0 - lift_l, 8.0, 4.0), Color(0.1, 0.1, 0.1))
	draw_rect(Rect2(fr.x - 4.0 + side * 2.0, fr.y - 4.0 - lift_r, 8.0, 4.0), Color(0.1, 0.1, 0.1))
	# Leichtes Auf und Ab des Oberkörpers
	var bob: float = absf(sin(_walk)) * 1.5 * _move_amount
	draw_set_transform(Vector2(0, -bob), 0.0, Vector2.ONE)
	# Rumpf
	draw_rect(Rect2(-10.0, -46.0, 20.0, 26.0), suit)
	draw_rect(Rect2(-10.0, -46.0, 6.0, 26.0), suit.lightened(0.15))
	draw_rect(Rect2(-10.0, -24.0, 20.0, 3.0), Color(0.1, 0.1, 0.12))  # Gürtel
	# Warnweste-Streifen
	draw_rect(Rect2(-10.0, -36.0, 20.0, 3.0), Color(0.95, 0.8, 0.15))
	# Arme zum Griff (nach vorne)
	var hand := Vector2(_dir.x * 14.0, -32.0 + _dir.y * 6.0)
	draw_line(Vector2(-9.0, -42.0), hand + Vector2(-4, 0), suit_dark, 5.0)
	draw_line(Vector2(9.0, -42.0), hand + Vector2(4, 0), suit_dark, 5.0)
	draw_circle(hand + Vector2(-4, 0), 2.6, skin)
	draw_circle(hand + Vector2(4, 0), 2.6, skin)
	# Kopf mit Mütze
	var head := Vector2(side * 1.5, -54.0)
	draw_circle(head, 8.0, skin)
	if facing_back:
		draw_circle(head + Vector2(0, -1), 8.0, Color(0.32, 0.22, 0.14))
	elif facing_front:
		draw_circle(head + Vector2(-3, 0), 1.2, Color(0.15, 0.1, 0.08))
		draw_circle(head + Vector2(3, 0), 1.2, Color(0.15, 0.1, 0.08))
	else:
		draw_circle(head + Vector2(side * 4.0, 0), 1.2, Color(0.15, 0.1, 0.08))
	draw_rect(Rect2(head.x - 8.5, head.y - 9.0, 17.0, 5.0), Color(0.12, 0.25, 0.5))
	draw_rect(Rect2(head.x - 8.5 + side * 6.0, head.y - 5.0, 17.0, 2.0), Color(0.1, 0.2, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
