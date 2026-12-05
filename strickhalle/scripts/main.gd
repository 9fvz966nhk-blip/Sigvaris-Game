extends Node2D
## Strickhalle: legt 20 Maschinen an (10 oben, 10 unten), führt die Schicht und Statistik.

@export var machine_scene: PackedScene
## Dauer einer Schicht in Minuten.
@export var shift_minutes: float = 8.0
## Störungshäufigkeit am Schichtende (Faktor, steigt linear von 1 an).
@export var difficulty_end: float = 2.2
@export var top_row_y: float = 330.0
@export var bottom_row_y: float = 840.0
@export var first_x: float = 240.0
@export var spacing: float = 160.0
@export var brand: String = "MERZ"
## Sekunden pro Warenstück (für alle Maschinen).
@export var piece_time: float = 10.0
@export var faults_per_minute: float = 0.15
## Titel auf dem Startbildschirm.
@export var game_title: String = "Das Sigvaris Spiel"
@export var game_subtitle: String = "Strickhalle – 20 Maschinen, eine Schicht"

const YARN_COLORS: Array[Color] = [
	Color(0.85, 0.3, 0.3), Color(0.3, 0.5, 0.85), Color(0.95, 0.95, 0.92),
	Color(0.25, 0.25, 0.28), Color(0.4, 0.7, 0.4), Color(0.9, 0.7, 0.3),
	Color(0.6, 0.4, 0.75),
]

@onready var _machines_root: Node2D = $Objects
@onready var _player: Worker = $Objects/Player
@onready var _hud: Hud = $HUD
@onready var _shipping: Station = $Objects/Shipping
@onready var _camera: HallCamera = $Camera

var machines: Array[KnittingMachine] = []
var elapsed: float = 0.0
var delivered: int = 0
var faults_fixed: int = 0
var ended: bool = false
var started: bool = false
var _ended_at_ms: int = 0


func _ready() -> void:
	_spawn_machines()
	_hud.machines = machines
	_player.cart_changed.connect(_on_cart_changed)
	_player.hint_changed.connect(_hud.set_hint)
	_player.goods_delivered.connect(_on_goods_delivered)
	_hud.set_cart(0, 0, _player.yarn_capacity, _player.goods_capacity)
	# Main läuft auch in der Pause (für Esc/R), die Halle selbst hält an
	process_mode = Node.PROCESS_MODE_ALWAYS
	_machines_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	_hud.start_requested.connect(_on_start)
	_camera.follow_target = _player
	_hud.zoom_requested.connect(_camera.zoom_by)
	get_tree().paused = true
	_hud.show_intro(game_title, game_subtitle, _rules_text())


func _rules_text() -> String:
	return ("Du betreust 20 Strickmaschinen eine Schicht lang (%d Minuten).\n\n" % roundi(shift_minutes)
		+ "Rot = Störung: Maschine anklicken, du reparierst sie.\n"
		+ "Gelb = Garn leer: Garn im Garnlager links holen, dann Maschine anklicken.\n"
		+ "Blau = Box voll: Bei 20 Stück steht die Maschine, bis du die Box leerst.\n"
		+ "Ware rechts am Warenausgang abliefern.\n\n"
		+ "Ziel: viel Ware liefern und die Maschinen am Laufen halten.")


func _on_start() -> void:
	started = true
	get_tree().paused = false
	Game.say("Schichtbeginn! Garn links holen, Ware rechts abliefern.", Color.WHITE)


func _spawn_machines() -> void:
	for i in 20:
		var m: KnittingMachine = machine_scene.instantiate()
		var top: bool = i < 10
		m.number = i + 1
		m.faces_down = top
		m.brand = brand
		m.piece_time = piece_time * randf_range(0.9, 1.15)
		m.faults_per_minute = faults_per_minute
		m.yarn_color = YARN_COLORS[(i * 3) % YARN_COLORS.size()]
		m.position = Vector2(first_x + (i % 10) * spacing, top_row_y if top else bottom_row_y)
		_machines_root.add_child(m)
		# Startzustand gestaffelt, damit nicht alles gleichzeitig passiert
		m.box_count = randi_range(0, 13)
		m.yarn_left = randi_range(6, m.pieces_per_yarn)
		m.progress = randf()
		m.state_changed.connect(_on_machine_state_changed)
		m.repaired.connect(_on_machine_repaired)
		machines.append(m)
	# Zwei Maschinen starten mit einer Störung
	machines.pick_random().start_fault()
	machines.pick_random().start_fault()


func _process(delta: float) -> void:
	if not started:
		return
	if Input.is_action_just_pressed("pause") and not ended:
		_toggle_pause()
	if Input.is_action_just_pressed("restart") and (ended or get_tree().paused):
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("mute"):
		var muted: bool = not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, muted)
		Game.say("Ton aus" if muted else "Ton an")
	if get_tree().paused:
		return
	elapsed += delta
	var total: float = shift_minutes * 60.0
	var diff: float = lerpf(1.0, difficulty_end, clampf(elapsed / total, 0.0, 1.0))
	var running: int = 0
	for m in machines:
		m.difficulty = diff
		if m.state == KnittingMachine.State.RUNNING:
			running += 1
	_hud.set_time(total - elapsed)
	_hud.set_stats(delivered, efficiency(), running, machines.size())
	if elapsed >= total:
		_end_shift()


func efficiency() -> float:
	var run: float = 0.0
	var all: float = 0.0
	for m in machines:
		run += m.run_time
		all += m.total_time
	return run / all if all > 0.0 else 1.0


## Am Schichtende startet ein Tippen/Klick eine neue Schicht (für Handy ohne Tastatur).
func _input(event: InputEvent) -> void:
	if not ended or Time.get_ticks_msec() - _ended_at_ms < 1500:
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		get_tree().paused = false
		get_tree().reload_current_scene()


func _toggle_pause() -> void:
	var p: bool = not get_tree().paused
	get_tree().paused = p
	if p:
		_hud.show_overlay("PAUSE\n\nEsc: weiter   ·   R: neue Schicht")
	else:
		_hud.hide_overlay()


func _end_shift() -> void:
	ended = true
	_ended_at_ms = Time.get_ticks_msec()
	get_tree().paused = true
	var eff: int = roundi(efficiency() * 100.0)
	var grade: String = "Meisterlich!" if eff >= 85 else ("Gute Schicht" if eff >= 70 else ("Geht so" if eff >= 50 else "Die Halle stand zu oft still"))
	_hud.show_overlay("SCHICHTENDE\n\nGeliefert: %d Stück\nStörungen behoben: %d\nNutzungsgrad: %d %%\n\n%s\n\nTippen, Klicken oder R: neue Schicht" % [delivered, faults_fixed, eff, grade])


func _on_cart_changed(yarn: int, goods: int) -> void:
	_hud.set_cart(yarn, goods, _player.yarn_capacity, _player.goods_capacity)


func _on_goods_delivered(count: int) -> void:
	delivered += count
	Game.say("%d Stück abgeliefert" % count, Game.COLOR_OK)


func _on_machine_repaired(m: KnittingMachine) -> void:
	faults_fixed += 1
	Game.say("%s läuft wieder" % m.machine_name(), Game.COLOR_OK)


func _on_machine_state_changed(m: KnittingMachine, _old_state: int) -> void:
	match m.state:
		KnittingMachine.State.FAULT:
			Game.say("%s: Störung – %s" % [m.machine_name(), m.fault_name()], Game.COLOR_FAULT)
		KnittingMachine.State.NO_YARN:
			Game.say("%s: Garn leer" % m.machine_name(), Game.COLOR_YARN)
		KnittingMachine.State.BOX_FULL:
			Game.say("%s: Box voll (20 Stück)" % m.machine_name(), Game.COLOR_BOX)
