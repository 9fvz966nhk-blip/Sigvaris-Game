class_name KnittingMachine
extends StaticBody2D
## Rundstrickmaschine von oben: Garngatter (Spulen), Strickzylinder,
## Bedienpult, Signalsäule und Warenbox zum Gang hin.

signal state_changed(machine: KnittingMachine, old_state: int)
signal piece_produced(machine: KnittingMachine)
signal repaired(machine: KnittingMachine)

enum State { RUNNING, FAULT, NO_YARN, BOX_FULL }

## Störungsarten: Name und Reparaturzeit in Sekunden (E gedrückt halten).
const KNIT_SOUND: AudioStreamWAV = preload("res://assets/sounds/knit_loop.wav")
const ALARM_SOUND: AudioStream = preload("res://assets/sounds/alarm.wav")

const FAULTS: Array[Dictionary] = [
	{"name": "Fadenbruch", "time": 2.0},
	{"name": "Nadelbruch", "time": 4.0},
	{"name": "Ölmangel", "time": 1.5},
	{"name": "Sensor-Alarm", "time": 2.5},
	{"name": "Loch im Gestrick", "time": 3.0},
	{"name": "Fadenführer klemmt", "time": 3.5},
	# Mechanische Störungen: nur der Techniker kann sie beheben (er braucht doppelt so lang)
	{"name": "Motor defekt", "time": 5.0, "mech": true},
	{"name": "Zylinder verklemmt", "time": 6.0, "mech": true},
	{"name": "Elektrikfehler", "time": 4.5, "mech": true},
]

const K := 0.55            # Ellipsen-Verhältnis der Schrägansicht (wie im Schiessstand)
const CAB_W := 62.0         # Breite Maschinenschrank
const CAB_D := 28.0         # Tiefe Schrank auf dem Bildschirm
const CAB_H := 76.0         # Höhe Schrank
const CREEL_RX := 58.0      # Spulengestell: halbe Breite
const CREEL_RY := 18.0      # Spulengestell: halbe Tiefe (Bildschirm)
const CREEL_H1 := 126.0     # untere Spulenebene
const CREEL_H2 := 148.0     # obere Spulenebene
const BOX_OFFSET_FRONT := 78.0   # Abstand Warenbox, wenn sie vor der Maschine steht (obere Reihe)
const BOX_OFFSET_BACK := 170.0   # dahinter (untere Reihe), damit das Gestell sie nicht verdeckt
const BOX_W := 76.0
const BOX_D := 24.0        # Tiefe der Box auf dem Bildschirm
const BOX_H := 34.0

@export var number: int = 1
## true: Warenbox zeigt nach unten (obere Reihe), false: nach oben.
@export var faces_down: bool = true
@export var brand: String = "MERZ"
## Garnfarbe (Index in Game.YARN_COLORS), passt zu einem Regal.
@export var yarn_index: int = 0
var yarn_color: Color = Color(0.85, 0.3, 0.3)
## Sekunden pro gestricktem Warenstück.
@export var piece_time: float = 10.0
## Stück pro Box, danach steht die Maschine bis zum Leeren.
@export var box_capacity: int = 20
## So viele Stück reicht eine volle Garnbestückung.
@export var pieces_per_yarn: int = 30
## Störungen pro Minute (wird mit difficulty multipliziert).
@export var faults_per_minute: float = 0.2
## Anteil der Störungen, die einen Techniker brauchen.
@export_range(0.0, 1.0) var mechanic_chance: float = 0.667
## Bereich, in dem die Zustandsschilder bleiben (Weltkoordinaten x).
@export var status_min_x: float = 182.0
@export var status_max_x: float = 1738.0

var state: State = State.RUNNING
var box_count: int = 0
var yarn_left: int = 30
var progress: float = 0.0
var fault_index: int = -1
var repair_progress: float = 0.0
var difficulty: float = 1.0
var run_time: float = 0.0
var total_time: float = 0.0
var highlighted: bool = false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()
## Sekunden zwischen zwei Neuzeichnungen (Animation des Zylinders usw.).
@export var redraw_interval: float = 0.05
var _redraw_t: float = 0.0
## Techniker ist gerufen (unterwegs oder am Reparieren).
var mechanic_called: bool = false
var mechanic_working: bool = false

var _cyl_angle: float = 0.0
var _blink: float = 0.0
var _repair_visible: float = 0.0
var _font: Font
var _knit_player: AudioStreamPlayer2D
var _alarm_player: AudioStreamPlayer2D

## Lautstärke des Strickgeräuschs pro Maschine.
@export var knit_volume_db: float = -13.0
@export var alarm_volume_db: float = -6.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	add_to_group("machines")
	yarn_color = Game.yarn_color(yarn_index)
	_redraw_t = randf() * redraw_interval  # verteilt die Arbeit auf verschiedene Bilder
	yarn_left = pieces_per_yarn
	_setup_sound()
	# Kollision der Warenbox samt Abzug zur Gangseite schieben
	var bc := $BoxCollision as CollisionShape2D
	var far: float = _box_offset() + 14.0
	(bc.shape as RectangleShape2D).size = Vector2(80.0, far - 30.0)
	bc.position = Vector2(0.0, _dir() * (far + 30.0) * 0.5)


func _process(delta: float) -> void:
	total_time += delta
	_blink += delta
	_repair_visible = maxf(0.0, _repair_visible - delta)
	if state == State.RUNNING:
		run_time += delta
		_cyl_angle = fmod(_cyl_angle + delta * 2.4, TAU)
		progress += delta / piece_time
		if progress >= 1.0:
			progress -= 1.0
			_produce_piece()
		if state == State.RUNNING and randf() < faults_per_minute / 60.0 * difficulty * delta:
			start_fault()
	# Nicht jedes Bild neu zeichnen: 20 Mal pro Sekunde reicht und spart viel Rechenzeit (Browser)
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t += redraw_interval
		queue_redraw()


# --- Öffentliche Schnittstelle ---------------------------------------------

func get_service_point() -> Vector2:
	return global_position + Vector2(0.0, _dir() * _box_offset())


## Hier stellt sich der Arbeiter hin (im Gang vor der Warenbox).
func stand_point() -> Vector2:
	return get_service_point() + Vector2(0.0, _dir() * 26.0)


## Trifft ein Mausklick (Weltkoordinaten) Maschine oder Warenbox?
func hit_test(world: Vector2) -> bool:
	var l: Vector2 = world - global_position
	if Rect2(-64.0, -CREEL_H2 - 12.0, 128.0, CREEL_H2 + 12.0 + CAB_D * 0.5 + 6.0).has_point(l):
		return true
	var bc := Vector2(0.0, _dir() * _box_offset())
	return Rect2(bc.x - BOX_W * 0.5 - 6.0, bc.y - BOX_D * 0.5 - BOX_H - 6.0, BOX_W + 12.0, BOX_H + BOX_D + 12.0).has_point(l)


func machine_name() -> String:
	return "M%02d" % number


func yarn_fraction() -> float:
	return float(yarn_left) / float(pieces_per_yarn)


func needs_yarn() -> bool:
	return yarn_left < pieces_per_yarn


func refill_yarn() -> void:
	yarn_left = pieces_per_yarn
	_refresh_state()


## Nimmt bis zu max_count Stück aus der Box und gibt die Anzahl zurück.
func take_goods(max_count: int) -> int:
	var n: int = mini(box_count, max_count)
	box_count -= n
	_refresh_state()
	return n


func start_fault(index: int = -1) -> void:
	if fault_index >= 0:
		return
	if index < 0:
		var pool: Array[int] = []
		var want_mech: bool = randf() < mechanic_chance
		for i in FAULTS.size():
			if bool(FAULTS[i].get("mech", false)) == want_mech:
				pool.append(i)
		index = pool.pick_random()
	fault_index = index
	repair_progress = 0.0
	mechanic_called = false
	mechanic_working = false
	_refresh_state()


func fault_name() -> String:
	return "" if fault_index < 0 else String(FAULTS[fault_index]["name"])


## Braucht die aktuelle Störung einen Techniker?
func needs_mechanic() -> bool:
	return fault_index >= 0 and bool(FAULTS[fault_index].get("mech", false))


func yarn_name() -> String:
	return Game.yarn_name(yarn_index)


func repair_time() -> float:
	return 0.0 if fault_index < 0 else float(FAULTS[fault_index]["time"])


func repair_fraction() -> float:
	return 0.0 if fault_index < 0 else clampf(repair_progress / repair_time(), 0.0, 1.0)


## Ein Reparaturschritt. Gibt true zurück, wenn die Störung behoben ist.
func repair(delta: float) -> bool:
	if fault_index < 0:
		return false
	repair_progress += delta
	_repair_visible = 0.3
	if repair_progress >= repair_time():
		fault_index = -1
		repair_progress = 0.0
		mechanic_called = false
		mechanic_working = false
		_refresh_state()
		repaired.emit(self)
		return true
	return false


func state_color() -> Color:
	match state:
		State.FAULT:
			return Game.COLOR_MECH if needs_mechanic() else Game.COLOR_FAULT
		State.NO_YARN:
			return Game.COLOR_YARN
		State.BOX_FULL:
			return Game.COLOR_BOX
	return Game.COLOR_OK


func state_text() -> String:
	match state:
		State.FAULT:
			if needs_mechanic():
				if mechanic_working:
					return "Techniker repariert %d %%" % roundi(repair_fraction() * 100.0)
				if mechanic_called:
					return "Techniker kommt"
				return "Techniker nötig: " + fault_name()
			return "Störung: " + fault_name()
		State.NO_YARN:
			return "Garn leer (%s)" % yarn_name()
		State.BOX_FULL:
			return "Box voll"
	return "läuft"


# --- Intern ------------------------------------------------------------------

func _setup_sound() -> void:
	# Schleife einmal am gemeinsamen Klang einstellen (funktioniert unabhängig von den Import-Einstellungen)
	var wav: AudioStreamWAV = KNIT_SOUND
	if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	_knit_player = AudioStreamPlayer2D.new()
	_knit_player.stream = wav
	_knit_player.volume_db = knit_volume_db
	_knit_player.max_distance = 1500.0
	_knit_player.attenuation = 1.2
	_knit_player.pitch_scale = clampf(10.0 / piece_time, 0.8, 1.2) * randf_range(0.97, 1.03)
	_knit_player.position = Vector2(0.0, -CAB_H)
	add_child(_knit_player)
	_alarm_player = AudioStreamPlayer2D.new()
	_alarm_player.stream = ALARM_SOUND
	_alarm_player.volume_db = alarm_volume_db
	_alarm_player.max_distance = 2200.0
	add_child(_alarm_player)
	_update_sound.call_deferred(false)


func _update_sound(alarm: bool) -> void:
	if _knit_player == null:
		return
	if state == State.RUNNING:
		if not _knit_player.playing:
			_knit_player.play(randf() * 1.9)
	else:
		_knit_player.stop()
	if alarm:
		_alarm_player.play()


func _dir() -> float:
	return 1.0 if faces_down else -1.0


func _box_offset() -> float:
	return BOX_OFFSET_FRONT if faces_down else BOX_OFFSET_BACK


func _produce_piece() -> void:
	box_count += 1
	yarn_left = maxi(0, yarn_left - 1)
	piece_produced.emit(self)
	_refresh_state()


func _refresh_state() -> void:
	var new_state: State = State.RUNNING
	if fault_index >= 0:
		new_state = State.FAULT
	elif box_count >= box_capacity:
		new_state = State.BOX_FULL
	elif yarn_left <= 0:
		new_state = State.NO_YARN
	if new_state != state:
		var old: State = state
		state = new_state
		queue_redraw()
		_update_sound(new_state == State.FAULT)
		state_changed.emit(self, old)


# --- Zeichnen (Schrägansicht: Boden als Ellipse, Höhe geht nach oben) ---------

func _ell(c: Vector2, rx: float, ry: float, a0: float = 0.0, a1: float = TAU, n: int = 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _fill_ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	Draw2.ellipse(self, c, rx, ry, col)


## Senkrechter Zylinder mit Fusspunkt c: Mantel in Streifen (links hell, rechts dunkel).
func _cylinder(c: Vector2, r: float, h0: float, h1: float, dark: Color, light: Color, strips: int = 10) -> void:
	for n in strips:
		var x0: float = -r + 2.0 * r * float(n) / float(strips)
		var x1: float = -r + 2.0 * r * float(n + 1) / float(strips)
		var t: float = (float(n) + 0.5) / float(strips)
		var l: float = clampf(1.0 - absf(t - 0.3) * 1.7, 0.0, 1.0)
		var xm: float = (x0 + x1) * 0.5
		var off: float = K * sqrt(maxf(r * r - xm * xm, 0.0))
		Draw2.rect(self, Rect2(c.x + x0, c.y - h1 + off, x1 - x0 + 0.6, h1 - h0), dark.lerp(light, l))


## Quader mit Fusspunkt-Mitte c (Tiefe in Bildschirm-Pixeln). Gibt die Vorderseite zurück.
func _block(c: Vector2, w: float, dpt: float, h0: float, h1: float, front: Color, top: Color) -> Rect2:
	var fr := Rect2(c.x - w * 0.5, c.y + dpt * 0.5 - h1, w, h1 - h0)
	Draw2.rect(self, Rect2(c.x - w * 0.5, c.y - dpt * 0.5 - h1, w, dpt), top)
	Draw2.rect(self, fr, front)
	Draw2.line(self, fr.position, fr.position + Vector2(w, 0), top.lightened(0.25), 1.0)
	return fr


## Punkt des Spulengestells: Bodenpunkt (x, y) auf Höhe h.
func _cp(x: float, y: float, h: float) -> Vector2:
	return Vector2(x, y - h)


## Texte erst am Ende zeichnen: so wechselt die Grafikkarte nur einmal zur Schrift (weniger Draw-Calls).
var _texts: Array = []


func _text(font: Font, pos: Vector2, txt: String, align: HorizontalAlignment, width: float, size: int, col: Color) -> void:
	_texts.append([font, pos, txt, align, width, size, col])


func _draw() -> void:
	_texts.clear()
	_draw_parts()
	for t in _texts:
		draw_string(t[0], t[1], t[2], t[3], t[4], t[5], t[6])


func _draw_parts() -> void:
	var d: float = _dir()
	var box_c := Vector2(0.0, d * _box_offset())
	if not faces_down:
		_draw_box(box_c)  # Box steht hinter der Maschine
	_draw_machine()
	if faces_down:
		_draw_box(box_c)  # Box steht vor der Maschine
	_draw_status(box_c)


func _draw_machine() -> void:
	var problem: bool = state != State.RUNNING
	var blink_on: bool = fmod(_blink, 0.6) < 0.35
	var fill: float = yarn_fraction()
	var tube := Color(0.1, 0.1, 0.11)
	var tube_hi := Color(0.32, 0.33, 0.35)

	# Schatten nach rechts unten
	Draw2.poly(self, PackedVector2Array([Vector2(-CAB_W * 0.5, CAB_D * 0.5), Vector2(CAB_W * 0.5, CAB_D * 0.5), Vector2(CAB_W * 0.5 + 46.0, -CAB_D * 0.5 + 4.0), Vector2(-CAB_W * 0.5 + 46.0, -CAB_D * 0.5 + 4.0)]), Color(0, 0, 0, 0.22))
	_fill_ell(Vector2(-50.0 + 6.0, 4.0), 14.0, 6.0, Color(0, 0, 0, 0.18))

	# Absaugung links: Sammelbehälter mit Filterflasche
	var sx := -50.0
	Draw2.rect(self, Rect2(sx - 2.0, -26.0, 4.0, 26.0), Color(0.55, 0.57, 0.6))
	_cylinder(Vector2(sx, 0.0), 6.0, 26.0, 52.0, Color(0.2, 0.2, 0.22), Color(0.5, 0.52, 0.55))
	for k in 3:
		Draw2.rect(self, Rect2(sx - 6.0, -32.0 - k * 7.0, 12.0, 2.0), Color(0.75, 0.77, 0.8))
	_cylinder(Vector2(sx, 0.0), 8.0, 52.0, 76.0, Color(0.55, 0.58, 0.62, 0.9), Color(0.9, 0.92, 0.95, 0.9))
	_fill_ell(Vector2(sx, -76.0), 8.0, 4.4, Color(0.75, 0.78, 0.82))
	Draw2.polyline(self, PackedVector2Array([Vector2(sx, -78.0), Vector2(sx + 4.0, -92.0), Vector2(-14.0, -CAB_H - 18.0)]), Color(0.75, 0.77, 0.8), 4.0)

	# Maschinenschrank
	var front: Rect2 = _block(Vector2.ZERO, CAB_W, CAB_D, 4.0, CAB_H, Color(0.84, 0.85, 0.86), Color(0.93, 0.94, 0.95))
	Draw2.rect(self, Rect2(front.position.x, front.position.y, 6.0, front.size.y), Color(0.92, 0.93, 0.94))
	Draw2.rect(self, Rect2(front.end.x - 7.0, front.position.y, 7.0, front.size.y), Color(0.68, 0.7, 0.72))
	Draw2.rect(self, front, Color(0.55, 0.57, 0.6), false, 1.0)
	for fx in [-CAB_W * 0.5 + 5.0, CAB_W * 0.5 - 9.0]:
		Draw2.rect(self, Rect2(fx, CAB_D * 0.5 - 4.0, 4.0, 4.0), Color(0.25, 0.25, 0.27))  # Füsse
	# Lüftungsschlitze links unten
	for k in 5:
		Draw2.line(self, Vector2(front.position.x + 8.0, front.end.y - 10.0 - k * 4.0), Vector2(front.position.x + 22.0, front.end.y - 10.0 - k * 4.0), Color(0.6, 0.62, 0.65), 1.5)
	# Bildschirm und Taster rechts oben
	var scr := Rect2(front.position.x + 26.0, front.position.y + 7.0, 22.0, 17.0)
	Draw2.rect(self, scr.grow(1.5), Color(0.3, 0.32, 0.35))
	Draw2.rect(self, scr, Color(0.12, 0.2, 0.32))
	Draw2.rect(self, Rect2(scr.position + Vector2(2, 2), Vector2(scr.size.x - 4.0, 5.0)), state_color().darkened(0.15))
	for k in 3:
		Draw2.rect(self, Rect2(scr.position + Vector2(2.0, 9.0 + k * 2.5), Vector2(8.0 + k * 4.0, 1.2)), Color(0.5, 0.75, 1.0, 0.6))
	Draw2.circle(self, Vector2(scr.end.x + 6.0, scr.position.y + 3.0), 2.0, Color(0.2, 0.75, 0.3))
	Draw2.circle(self, Vector2(scr.end.x + 6.0, scr.position.y + 9.0), 2.0, Color(0.95, 0.75, 0.15))
	Draw2.circle(self, Vector2(scr.end.x + 6.0, scr.position.y + 15.0), 2.2, Color(0.85, 0.15, 0.15))
	# Marke und Nummernschild
	if not (state == State.FAULT and (_repair_visible > 0.0 or repair_progress > 0.0)):  # Reparaturbalken liegt dort
		_text(_font, Vector2(front.position.x + 6.0, front.position.y + 36.0), brand, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.15, 0.25, 0.45))
	var plate := Rect2(front.position.x + 27.0, front.end.y - 17.0, 29.0, 12.0)
	Draw2.rect(self, plate, Color(0.12, 0.12, 0.14))
	_text(_font, plate.position + Vector2(0, 10.0), machine_name(), HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 10, Color.WHITE)

	# Strickkopf auf dem Schrank: gelbe Abdeckungen, Nadelzylinder, Zuführer
	var top_c := Vector2(0.0, -CAB_H)
	_block(top_c + Vector2(-20.0, -2.0), 14.0, 10.0, 0.0, 14.0, Color(0.88, 0.7, 0.08), Color(1.0, 0.85, 0.25))
	_block(top_c + Vector2(20.0, -2.0), 14.0, 10.0, 0.0, 14.0, Color(0.88, 0.7, 0.08), Color(1.0, 0.85, 0.25))
	_block(top_c + Vector2(0.0, -8.0), 26.0, 8.0, 0.0, 26.0, Color(0.3, 0.32, 0.36), Color(0.45, 0.47, 0.5))
	_cylinder(top_c, 11.0, 0.0, 20.0, Color(0.4, 0.42, 0.45), Color(0.85, 0.87, 0.9))
	var cyl_top := top_c + Vector2(0.0, -20.0)
	_fill_ell(cyl_top, 11.0, 11.0 * K, Color(0.55, 0.57, 0.6))
	for k in 16:
		var a: float = _cyl_angle * 1.5 + TAU * k / 16.0
		Draw2.line(self, cyl_top + Vector2(cos(a) * 7.0, sin(a) * 7.0 * K), cyl_top + Vector2(cos(a) * 11.0, sin(a) * 11.0 * K), Color(0.25, 0.25, 0.28), 1.0)
	_fill_ell(cyl_top, 6.0, 6.0 * K, yarn_color.lightened(0.3))
	Draw2.polyline(self, _ell(cyl_top + Vector2(0, -6.0), 18.0, 18.0 * K, 0.0, TAU, 20), Color(0.2, 0.2, 0.22), 2.0)
	if state == State.FAULT and blink_on:
		Draw2.polyline(self, _ell(cyl_top, 20.0, 20.0 * K, 0.0, TAU, 24), Game.COLOR_FAULT, 3.0)
		Draw2.rect(self, front.grow(2.0), Game.COLOR_FAULT, false, 2.0)

	# Spulengestell aus schwarzen Rohren, zwei Ebenen
	var rx: float = CREEL_RX
	var ry: float = CREEL_RY
	var levels: Array[float] = [CREEL_H1, CREEL_H2]
	# hintere Spulen und hintere Rohre zuerst
	for h in levels:
		Draw2.line(self, _cp(-rx, -ry, h), _cp(rx, -ry, h), tube, 2.5)
		Draw2.line(self, _cp(-rx, -ry, h), _cp(-rx, ry, h), tube, 2.5)
		Draw2.line(self, _cp(rx, -ry, h), _cp(rx, ry, h), tube, 2.5)
		_draw_spool_h(_cp(-rx * 0.5, -ry, h), fill)
		_draw_spool_h(_cp(rx * 0.5, -ry, h), fill)
		_draw_spool_end(_cp(-rx, 0.0, h), fill)
		_draw_spool_end(_cp(rx, 0.0, h), fill)
	for x in [-rx, rx]:
		Draw2.line(self, _cp(x, -ry, CREEL_H1), _cp(x, -ry, CREEL_H2), tube, 2.5)
	# Stützen vom Schrank nach oben (mit Knick wie beim Vorbild)
	for x in [-24.0, 24.0]:
		var base := Vector2(x, -CAB_D * 0.5 + 4.0 - CAB_H)
		var bend := Vector2(x * 1.6, base.y - 30.0)
		Draw2.polyline(self, PackedVector2Array([base, base + Vector2(0, -12.0), bend, _cp(x * 2.0, 0.0, CREEL_H1)]), tube, 3.5)
		Draw2.line(self, base + Vector2(-1, 0), base + Vector2(-1, -12.0), tube_hi, 1.0)
	Draw2.line(self, _cp(0.0, -ry, CREEL_H1), _cp(0.0, ry, CREEL_H1), tube, 2.5)
	Draw2.line(self, _cp(-rx, 0.0, CREEL_H2), _cp(rx, 0.0, CREEL_H2), tube, 2.5)
	Draw2.line(self, _cp(0.0, 0.0, CREEL_H1), _cp(0.0, 0.0, CREEL_H2 + 8.0), tube, 3.0)
	# Fäden von den Spulen zum Strickkopf
	if fill > 0.0:
		for h in levels:
			for x in [-rx * 0.5, rx * 0.5]:
				Draw2.line(self, _cp(x, ry, h), cyl_top + Vector2(x * 0.15, -6.0), Color(1, 1, 1, 0.35), 1.0)
	# vordere Rohre und Spulen
	for h in levels:
		Draw2.line(self, _cp(-rx, ry, h), _cp(rx, ry, h), tube, 2.5)
		Draw2.line(self, _cp(-rx, ry, h), _cp(-rx, ry, h) + Vector2(0, -2), tube_hi, 1.0)
		_draw_spool_h(_cp(-rx * 0.5, ry, h), fill)
		_draw_spool_h(_cp(rx * 0.5, ry, h), fill)
	for x in [-rx, rx]:
		Draw2.line(self, _cp(x, ry, CREEL_H1), _cp(x, ry, CREEL_H2), tube, 2.5)

	_draw_signal_tower(problem, blink_on)

	# Reparaturbalken auf der Schrankfront
	if state == State.FAULT and (_repair_visible > 0.0 or repair_progress > 0.0):
		var bar := Rect2(front.position.x - 4.0, front.get_center().y - 6.0, CAB_W + 8.0, 12.0)
		Draw2.rect(self, bar, Color(0.1, 0.1, 0.1, 0.9))
		Draw2.rect(self, Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4.0) * repair_fraction(), 8.0)), Color(1.0, 0.75, 0.2))


## Liegende Spule (Achse quer), Durchmesser je nach Garnvorrat.
func _draw_spool_h(p: Vector2, fill: float) -> void:
	var r: float = 2.0 + 4.5 * fill
	var half: float = 10.0
	Draw2.rect(self, Rect2(p.x - half - 3.0, p.y - 1.2, (half + 3.0) * 2.0, 2.4), Color(0.9, 0.88, 0.82))  # Hülse
	if fill <= 0.0:
		return
	Draw2.rect(self, Rect2(p.x - half, p.y - r, half * 2.0, r * 2.0), yarn_color)
	Draw2.rect(self, Rect2(p.x - half, p.y - r, half * 2.0, r * 0.6), yarn_color.lightened(0.35))
	Draw2.rect(self, Rect2(p.x - half, p.y + r * 0.4, half * 2.0, r * 0.6), yarn_color.darkened(0.25))
	_fill_ell(Vector2(p.x + half, p.y), 2.0, r, yarn_color.darkened(0.15))


## Spule von der Stirnseite gesehen (an den Seitenrohren).
func _draw_spool_end(p: Vector2, fill: float) -> void:
	var r: float = 2.0 + 4.5 * fill
	if fill > 0.0:
		_fill_ell(p, r + 0.8, r + 0.8, yarn_color.darkened(0.3))
		_fill_ell(p, r, r, yarn_color)
		_fill_ell(p + Vector2(-r * 0.3, -r * 0.3), r * 0.35, r * 0.35, yarn_color.lightened(0.35))
	_fill_ell(p, 1.8, 1.8, Color(0.9, 0.88, 0.82))


func _draw_signal_tower(problem: bool, blink_on: bool) -> void:
	# Kleine Signalleuchte hinten rechts auf dem Schrank
	var base := Vector2(CAB_W * 0.5 - 6.0, CAB_D * 0.5 - 4.0 - CAB_H)
	Draw2.rect(self, Rect2(base.x - 1.5, base.y - 8.0, 3.0, 8.0), Color(0.55, 0.57, 0.6))
	var seg_states: Array[State] = [State.FAULT, State.NO_YARN, State.BOX_FULL, State.RUNNING]
	var seg_colors: Array[Color] = [Game.COLOR_FAULT, Game.COLOR_YARN, Game.COLOR_BOX, Game.COLOR_OK]
	var top_y: float = base.y - 8.0 - 4.0 * 7.0
	Draw2.rect(self, Rect2(base.x - 5.0, top_y - 3.0, 10.0, 3.0), Color(0.2, 0.2, 0.22))
	for i in 4:
		var on: bool = state == seg_states[i] and ((not problem) or blink_on)
		var c: Color = seg_colors[i] if on else seg_colors[i].darkened(0.65)
		var r := Rect2(base.x - 5.0, top_y + i * 7.0, 10.0, 6.5)
		Draw2.rect(self, r, c)
		Draw2.rect(self, Rect2(r.position + Vector2(1.5, 1), Vector2(2.5, 4.5)), Color(1, 1, 1, 0.35 if on else 0.1))
		if on:
			Draw2.circle(self, r.get_center(), 13.0, Color(c, 0.22))


func _draw_box(c: Vector2) -> void:
	var fabric: Color = yarn_color.lightened(0.25)
	var f: float = float(box_count) / float(box_capacity)
	var x0: float = c.x - BOX_W * 0.5
	var back_y: float = c.y - BOX_D * 0.5
	var front_y: float = c.y + BOX_D * 0.5
	# Schatten
	Draw2.poly(self, PackedVector2Array([Vector2(x0 + 6, front_y + 2), Vector2(x0 + BOX_W + 6, front_y + 2), Vector2(x0 + BOX_W + 24, back_y + 4), Vector2(x0 + 24, back_y + 4)]), Color(0, 0, 0, 0.2))
	# Innenraum (Boden und Rückwand)
	var opening := Rect2(x0, back_y - BOX_H, BOX_W, BOX_D)
	Draw2.rect(self, Rect2(x0, back_y - BOX_H, BOX_W, BOX_H + BOX_D), Color(0.2, 0.21, 0.22))
	# Inhalt: Warenstapel bis zur Füllhöhe
	if box_count > 0:
		var ch: float = f * BOX_H
		var surf := Rect2(x0 + 2.0, back_y - ch, BOX_W - 4.0, BOX_D)
		Draw2.rect(self, Rect2(x0 + 2.0, back_y - ch + BOX_D * 0.5, BOX_W - 4.0, ch + BOX_D * 0.5), fabric.darkened(0.2))
		Draw2.rect(self, surf, fabric)
		for k in 6:
			var lx: float = surf.position.x + 6.0 + k * 12.0
			Draw2.line(self, Vector2(lx, surf.position.y + 2), Vector2(lx, surf.end.y - 2), fabric.darkened(0.15), 2.0)
	# Vorderwand: Gitter, Ware scheint durch
	var front := Rect2(x0, front_y - BOX_H, BOX_W, BOX_H)
	Draw2.rect(self, front, Color(0.25, 0.27, 0.28, 0.55))
	if box_count > 0:
		var fh: float = f * BOX_H
		Draw2.rect(self, Rect2(x0 + 2.0, front_y - fh, BOX_W - 4.0, fh), Color(fabric.darkened(0.1), 0.75))
	var mesh := Color(0.62, 0.64, 0.66, 0.8)
	for k in 7:
		var x: float = x0 + k * BOX_W / 6.0
		Draw2.line(self, Vector2(x, front.position.y), Vector2(x, front.end.y), mesh, 1.0)
	for k in 3:
		var y: float = front.position.y + k * BOX_H / 3.0
		Draw2.line(self, Vector2(x0, y), Vector2(x0 + BOX_W, y), mesh, 1.0)
	# Rahmen
	var frame := Color(0.55, 0.57, 0.6)
	Draw2.rect(self, opening, frame, false, 2.0)
	Draw2.rect(self, front, frame, false, 2.5)
	Draw2.line(self, Vector2(x0, back_y - BOX_H), Vector2(x0, front_y - BOX_H), frame, 2.0)
	# Zählschild vorne
	var plate := Rect2(c.x - 22.0, front_y - BOX_H * 0.5 - 8.0, 44.0, 16.0)
	var full: bool = box_count >= box_capacity
	Draw2.rect(self, plate, Game.COLOR_BOX if full else Color(0.95, 0.95, 0.92))
	_text(_font, plate.position + Vector2(0, 12.5), "%d/%d" % [box_count, box_capacity], HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 12, Color.WHITE if full else Color(0.1, 0.1, 0.1))
	if highlighted:
		Draw2.rect(self, Rect2(x0 - 5.0, back_y - BOX_H - 5.0, BOX_W + 10.0, BOX_H + BOX_D + 10.0), Color(1.0, 0.9, 0.2, 0.95), false, 3.0)


func _draw_status(box_c: Vector2) -> void:
	if state == State.RUNNING:
		return
	var txt: String = state_text()
	var sy: float = box_c.y + BOX_D * 0.5 + 26.0 if faces_down else box_c.y - BOX_D * 0.5 - BOX_H - 10.0
	var w: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0
	# Nicht über Garnlager/Warenausgang hinausragen
	var x: float = -w * 0.5
	x += maxf(0.0, status_min_x - (global_position.x + x))
	x -= maxf(0.0, (global_position.x + x + w) - status_max_x)
	Draw2.rect(self, Rect2(x, sy - 14.0, w, 18.0), Color(0.1, 0.1, 0.12, 0.85))
	_text(_font, Vector2(x, sy - 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 13, state_color())
