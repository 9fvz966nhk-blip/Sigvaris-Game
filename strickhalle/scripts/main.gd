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
## Garnregale: Fusspunkt-y (hinter der oberen Reihe) und Breite je Regal.
@export var shelf_y: float = 160.0
@export var shelf_width: float = 140.0
## Sprechblasen des Strickers ab diesem Nutzungsgrad (und darunter).
@export var busy_level: float = 0.90
@export var angry_level: float = 0.80
## So oft (Sekunden) wiederholt er sich, solange es so bleibt.
@export var bubble_repeat: float = 40.0

@onready var _machines_root: Node2D = $Objects
@onready var _player: Worker = $Objects/Player
@onready var _hud: Hud = $HUD
@onready var _shipping: Station = $Objects/Shipping
@onready var _camera: HallCamera = $Camera

var _mechanic: Mechanic
var _bubble_level: int = 0
var _bubble_timer: float = 0.0

var machines: Array[KnittingMachine] = []
var elapsed: float = 0.0
var delivered: int = 0
var faults_fixed: int = 0
var ended: bool = false
var started: bool = false
var _ended_at_ms: int = 0


func _ready() -> void:
	_spawn_machines()
	_spawn_shelves()
	_mechanic = Mechanic.new()
	_mechanic.name = "Mechanic"
	_machines_root.add_child(_mechanic)
	_mechanic.job_done.connect(_on_mechanic_done)
	_player.gaps = _gap_positions()
	_player.mechanic_needed.connect(_hud.show_mechanic_dialog)
	_hud.mechanic_call_requested.connect(_on_call_mechanic)
	_hud.machines = machines
	_player.cart_changed.connect(_on_cart_changed)
	_player.hint_changed.connect(_hud.set_hint)
	_player.goods_delivered.connect(_on_goods_delivered)
	_hud.set_cart([], 0, _player.yarn_capacity, _player.goods_capacity)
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
		+ "Orange = Techniker nötig: hingehen und den Techniker rufen (er braucht doppelt so lang).\n"
		+ "Gelb = Garn leer: passende Farbe im Regal hinter der oberen Reihe holen, dann Maschine anklicken.\n"
		+ "Blau = Box voll: Bei 20 Stück steht die Maschine, bis du die Box leerst.\n"
		+ "Ware links an der Warenabgabe abliefern.\n\n"
		+ "Ziel: viel Ware liefern und die Maschinen am Laufen halten.")


func _on_start() -> void:
	started = true
	get_tree().paused = false
	Game.say("Schichtbeginn! Garn aus den Regalen hinten, Ware links abliefern.", Color.WHITE)


func _spawn_machines() -> void:
	for i in 20:
		var m: KnittingMachine = machine_scene.instantiate()
		var top: bool = i < 10
		m.number = i + 1
		m.faces_down = top
		m.brand = brand
		m.piece_time = piece_time * randf_range(0.9, 1.15)
		m.faults_per_minute = faults_per_minute
		m.yarn_index = (i * 3) % Game.YARN_COLORS.size()
		m.position = Vector2(first_x + (i % 10) * spacing, top_row_y if top else bottom_row_y)
		_machines_root.add_child(m)
		# Startzustand gestaffelt, damit nicht alles gleichzeitig passiert
		m.box_count = randi_range(0, 13)
		m.yarn_left = randi_range(6, m.pieces_per_yarn)
		m.progress = randf()
		m.state_changed.connect(_on_machine_state_changed)
		m.repaired.connect(_on_machine_repaired)
		machines.append(m)
	# Zwei Maschinen starten mit einer (normalen) Störung
	machines.pick_random().start_fault(randi() % 6)
	machines.pick_random().start_fault(randi() % 6)


## x der Lücken zwischen den Maschinen (dort kommt man zum Laufweg hinten).
func _gap_positions() -> Array[float]:
	var out: Array[float] = []
	for i in 9:
		out.append(first_x + spacing * (i + 0.5))
	return out


## Ein Regal pro Garnfarbe, mittig hinter der oberen Reihe, je vor einer Lücke.
func _spawn_shelves() -> void:
	var gaps: Array[float] = _gap_positions()
	var n: int = Game.YARN_COLORS.size()
	var start: int = (gaps.size() - n) / 2
	for c in n:
		var sh := YarnShelf.new()
		sh.color_index = c
		sh.width = minf(shelf_width, spacing - 12.0)
		sh.position = Vector2(gaps[start + c], shelf_y)
		_machines_root.add_child(sh)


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
	_update_bubble(delta)
	if elapsed >= total:
		_end_shift()


## Stricker meckert, wenn der Nutzungsgrad sinkt (90 %: viel los, 80 %: Fluchen).
func _update_bubble(delta: float) -> void:
	if elapsed < 15.0:
		return
	var eff: float = float(roundi(efficiency() * 100.0)) / 100.0
	var level: int = 0
	if eff <= angry_level + 0.001:
		level = 2
	elif eff <= busy_level + 0.001:
		level = 1
	_bubble_timer -= delta
	if level > _bubble_level or (level > 0 and _bubble_timer <= 0.0):
		_bubble_timer = bubble_repeat
		if level == 2:
			_player.say("Verdammte Sch#@%! Läuft nicht!", true)
		else:
			_player.say("Puh, viel los!")
	_bubble_level = level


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


func _on_call_mechanic(m: KnittingMachine) -> void:
	if _mechanic.call_to(m):
		var wait: String = " (wartet noch %d Auftrag)" % _mechanic.queue.size() if _mechanic.busy() and _mechanic.queue.size() > 0 and _mechanic.job != m else ""
		Game.say("Techniker für %s gerufen%s" % [m.machine_name(), wait], Game.COLOR_MECH)


func _on_mechanic_done(_m: KnittingMachine) -> void:
	_hud.close_mechanic_dialog_if_done()


func _on_cart_changed(yarn: Array, goods: int) -> void:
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
			if m.needs_mechanic():
				Game.say("%s: %s – Techniker nötig" % [m.machine_name(), m.fault_name()], Game.COLOR_MECH)
			else:
				Game.say("%s: Störung – %s" % [m.machine_name(), m.fault_name()], Game.COLOR_FAULT)
		KnittingMachine.State.NO_YARN:
			Game.say("%s: Garn %s leer" % [m.machine_name(), m.yarn_name()], Game.COLOR_YARN)
		KnittingMachine.State.BOX_FULL:
			Game.say("%s: Box voll (20 Stück)" % m.machine_name(), Game.COLOR_BOX)
