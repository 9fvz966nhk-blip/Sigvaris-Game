class_name Player
extends CharacterBody2D
## Soldat in schräger Ansicht (2,5D). Läuft mit WASD/Pfeilen und zielt zur Maus.
## Zwei Haltungen: locker (Waffe gesenkt, schaut in Laufrichtung) und im
## Anschlag (leicht geduckt, Waffe an der Schulter, schaut zur Maus).
## Nach magazine_size Schuss wird automatisch mit Animation nachgeladen.
## Alles liegt in einer gestauchten Bodenebene (Faktor ellipse_ratio) und wird
## je nach Höhe z nach oben versetzt gezeichnet, wie Kiste und Flaschen.

@export var speed: float = 120.0
## Näher als das am Fadenkreuz bleibt er mit W stehen.
@export var arrive_distance: float = 14.0
## Tempo im Anschlag (Anteil von speed).
@export var aim_speed_factor: float = 0.6
## Wie schnell die Stiefel beim Laufen pendeln.
@export var step_rate: float = 11.0
## Schuss pro Sekunde, solange "shoot" gehalten wird.
@export var fire_rate: float = 9.0
## Streuung in Radiant (±).
@export var spread: float = 0.025
## Schuss pro Magazin und Dauer des Nachladens.
@export var magazine_size: int = 20
@export var reload_time: float = 1.6
## Wie lange er nach dem letzten Schuss im Anschlag bleibt.
@export var aim_hold_time: float = 0.6
## Stauchung der Bodenebene (1 = Draufsicht, kleiner = schräger).
@export var ellipse_ratio: float = 0.55
## Höhen in Pixeln (aufrecht): Hüfte, Schultern, Helm.
@export var hip_height: float = 9.0
@export var shoulder_height: float = 19.0
@export var head_height: float = 27.0
## So viel tiefer ist er im Anschlag (geduckt).
@export var crouch_drop: float = 3.5

## Wird von der Hauptszene gesetzt (nur Klicks, die nicht auf Knöpfen landen).
var trigger_held: bool = false
## Zielwinkel in der Bodenebene (zur Maus).
var aim_angle: float = -PI / 2.0
var ammo: int = 20
var reloading: bool = false

## Blickrichtung des Körpers (folgt Laufrichtung oder Ziel).
var _facing: float = -PI / 2.0
## 0 = locker, 1 = im Anschlag
var _aim_blend: float = 0.0
var _aim_timer: float = 0.0
var _reload_t: float = 0.0
var _mag_dropped: bool = false
var _cooldown: float = 0.0
var _flash_time: float = 0.0
var _recoil: float = 0.0
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0
var _target: Vector2 = Vector2.ZERO

const OLIVE: Color = Color(0.42, 0.47, 0.27)
const OLIVE_DARK: Color = Color(0.31, 0.35, 0.2)
const TROUSERS: Color = Color(0.27, 0.3, 0.19)
const HELMET: Color = Color(0.36, 0.41, 0.23)
const BOOT: Color = Color(0.13, 0.12, 0.1)
const SKIN: Color = Color(0.86, 0.68, 0.52)
const GLOVE: Color = Color(0.15, 0.14, 0.12)
const GUN: Color = Color(0.07, 0.07, 0.08)
const MAG: Color = Color(0.12, 0.14, 0.18)
const LASER: Color = Color(1.0, 0.2, 0.14)
const CELL_GLOW: Color = Color(0.35, 0.85, 1.0)
const MUZZLE: Vector2 = Vector2(31.0, 2.5)
const OUTLINE_COL: Color = Color(0.1, 0.11, 0.07, 0.6)
## Griffpunkte am Gewehr (im Gewehr-Koordinatensystem)
const GRIP: Vector2 = Vector2(9.5, 4.0)
const FOREGRIP: Vector2 = Vector2(19.5, 2.0)
const MAG_POS: Vector2 = Vector2(15.5, 5.5)


func _ready() -> void:
	add_to_group("player_group")
	ammo = magazine_size
	_publish_ammo()
	Game.reset_requested.connect(_on_reset)


func _on_reset() -> void:
	ammo = magazine_size
	reloading = false
	_aim_blend = 0.0
	_aim_timer = 0.0
	_publish_ammo()


func _publish_ammo() -> void:
	Game.ammo = ammo
	Game.magazine_size = magazine_size
	Game.reload_progress = _reload_t / reload_time if reloading else -1.0


func _physics_process(delta: float) -> void:
	_target = Game.touch_aim if Game.touch_aim_active else get_global_mouse_position()
	var wants_fire: bool = trigger_held or Game.touch_fire

	# Haltung: beim Schiessen in den Anschlag, danach wieder locker
	if wants_fire and not reloading:
		_aim_timer = aim_hold_time
	else:
		_aim_timer -= delta
	var aiming: bool = _aim_timer > 0.0 and not reloading
	_aim_blend = move_toward(_aim_blend, 1.0 if aiming else 0.0, delta * (8.0 if aiming else 4.0))

	# Laufen relativ zum Fadenkreuz: W vor (zum Fadenkreuz), S zurück, A/D seitwärts
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var to_cross: Vector2 = _target - global_position
	var forward: Vector2 = to_cross.normalized() if to_cross.length() > 1.0 else Vector2.UP
	var right: Vector2 = Vector2(-forward.y, forward.x)
	var fwd_amount: float = -input.y
	if fwd_amount > 0.0 and to_cross.length() < arrive_distance:
		fwd_amount = 0.0  # am Fadenkreuz angekommen
	var dir: Vector2 = forward * fwd_amount + right * input.x
	dir = (dir + Game.touch_move).limit_length(1.0)
	velocity = dir * speed * lerpf(1.0, aim_speed_factor, _aim_blend)
	move_and_slide()
	global_position.x = clampf(global_position.x, 12.0, Game.FIELD_SIZE.x - 12.0)
	global_position.y = clampf(global_position.y, Game.PLAYER_MIN_Y, Game.PLAYER_MAX_Y)

	var moving: bool = dir.length_squared() > 0.01
	_walk_amount = move_toward(_walk_amount, 1.0 if moving else 0.0, delta * 6.0)
	if moving:
		_walk_phase += delta * step_rate * lerpf(1.0, 0.75, _aim_blend)

	# Zielwinkel: Bildschirm-Richtung zurück in die Bodenebene rechnen, damit
	# das Gewehr sichtbar genau auf die Maus zeigt.
	var to_target: Vector2 = _target - (global_position + Vector2(0.0, -_shoulder_z()))
	aim_angle = atan2(to_target.y / ellipse_ratio, to_target.x)

	# Körper dreht sich zum Ziel (im Anschlag) oder in Laufrichtung (locker)
	# Körper schaut immer zum Fadenkreuz
	_facing = rotate_toward(_facing, aim_angle, delta * 14.0)

	_update_reload(delta)

	_cooldown -= delta
	_flash_time -= delta
	_recoil = move_toward(_recoil, 0.0, delta * 30.0)
	if wants_fire and not reloading and _aim_blend > 0.7 and _cooldown <= 0.0:
		_cooldown += 1.0 / fire_rate
		_shoot()
	if _cooldown < 0.0:
		_cooldown = 0.0
	queue_redraw()


func _update_reload(delta: float) -> void:
	if not reloading:
		return
	_reload_t += delta
	var t: float = _reload_t / reload_time
	if not _mag_dropped and t > 0.25:
		_mag_dropped = true
		# leeres Magazin fällt zu Boden und bleibt liegen
		Game.stamp_rect_requested.emit(global_position + _to_screen(Vector2(14.0, 9.0), 0.0) + Vector2(0, 2),
			Vector2(7.0, 3.0), _facing + randf_range(-0.6, 0.6), MAG, Color(0.3, 0.45, 0.55))
		Game.mag_dropped.emit(global_position)
	if t >= 1.0:
		reloading = false
		ammo = magazine_size
		Game.reload_finished.emit()
	_publish_ammo()


func _start_reload() -> void:
	reloading = true
	_reload_t = 0.0
	_mag_dropped = false
	Game.reload_started.emit()
	_publish_ammo()


func _shoot() -> void:
	var origin: Vector2 = muzzle_position()
	var base: float = (_target - origin).angle()
	if origin.distance_to(_target) < 4.0:
		base = _plane_dir(aim_angle).angle()
	Game.bullet_fired.emit(origin, Vector2.from_angle(base + randf_range(-spread, spread)))
	_flash_time = 0.05
	_recoil = 2.5
	ammo -= 1
	if ammo <= 0:
		_start_reload()
	_publish_ammo()


## Mündung in Weltkoordinaten.
func muzzle_position() -> Vector2:
	return global_position + _plane(_shoulder_z() - 1.0) * MUZZLE


# --- Haltung ---------------------------------------------------------------

func _crouch() -> float:
	return crouch_drop * _aim_blend


func _hip_z() -> float:
	return hip_height - _crouch() * 0.7


func _shoulder_z() -> float:
	var bob: float = absf(sin(_walk_phase)) * 1.2 * _walk_amount * (1.0 - _aim_blend * 0.6)
	return shoulder_height - _crouch() + bob


func _head_z() -> float:
	return head_height - _crouch() * 1.2 + (_shoulder_z() - (shoulder_height - _crouch()))


## Lage des Gewehrs im Körper-Koordinatensystem: Drehung, Drehpunkt und Höhe.
## Locker: schräg vor dem Körper nach unten. Im Anschlag: nach vorne an der Schulter.
func _gun_pose() -> Dictionary:
	var a: float = _aim_blend
	var rot: float = lerpf(0.95, 0.0, a)
	var pivot: Vector2 = Vector2(lerpf(-2.0, 0.0, a) - _recoil, lerpf(-3.0, 0.0, a))
	var z: float = lerpf(_hip_z() + 4.0, _shoulder_z() - 1.0, a)
	if reloading:
		# Gewehr leicht gekippt vor die Brust
		var t: float = _reload_t / reload_time
		var tilt: float = sin(clampf(t, 0.0, 1.0) * PI)
		rot = lerpf(rot, 0.55, tilt)
		z += tilt * 2.0
		# Am Ende: Durchladen ruckt das Gewehr
		if t > 0.82:
			pivot.x -= sin((t - 0.82) / 0.18 * PI) * 2.5
	return {"rot": rot, "pivot": pivot, "z": z}


# --- Hilfen für die Bodenebene ----------------------------------------------

## Richtung in der Bodenebene als Bildschirm-Richtung.
func _plane_dir(angle: float) -> Vector2:
	return Vector2(cos(angle), sin(angle) * ellipse_ratio).normalized()


## Transform für Zeichnen in der Bodenebene auf Höhe z, gedreht in Blickrichtung.
func _plane(z: float, extra_scale: Vector2 = Vector2.ONE, angle: float = INF) -> Transform2D:
	var a: float = _facing if angle == INF else angle
	var squash: Transform2D = Transform2D(0.0, Vector2(1.0, ellipse_ratio), 0.0, Vector2(0.0, -z))
	return squash * Transform2D(a, extra_scale, 0.0, Vector2.ZERO)


func _to_screen(local: Vector2, z: float) -> Vector2:
	return _plane(z) * local


## Gewehr-Transform (Gewehr-Koordinaten → Bildschirm).
func _gun_xform() -> Transform2D:
	var pose: Dictionary = _gun_pose()
	return _plane(pose.z) * Transform2D(float(pose.rot), Vector2.ONE, 0.0, pose.pivot)


# --- Zeichnen ----------------------------------------------------------------

func _draw() -> void:
	var k: float = ellipse_ratio
	# Schatten am Boden nach rechts unten (wie bei den Flaschen)
	var soft: Texture2D = Explosion.soft_texture()
	var sw: float = 20.0
	draw_texture_rect(soft, Rect2(head_height * 0.3 - sw, 2.0 - sw * k * 0.7, sw * 2.0, sw * k * 1.4), false, Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2(0.0, 0.5), 0.0, Vector2(1.0, k))
	draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.22))

	# Stiefel am Boden, pendeln gegenläufig; im Anschlag breiterer Stand
	var swing: float = sin(_walk_phase) * 5.0 * _walk_amount
	var stance: float = 5.0 + _aim_blend * 1.5
	var foot_l: Vector2 = Vector2(-1.0 + swing + _aim_blend * 2.0, -stance)
	var foot_r: Vector2 = Vector2(-1.0 - swing - _aim_blend * 2.5, stance)
	draw_set_transform_matrix(_plane(0.0))
	for f: Vector2 in [foot_l, foot_r]:
		draw_rect(Rect2(f.x - 4.0, f.y - 2.5, 8.0, 5.0), BOOT)
		draw_rect(Rect2(f.x + 1.0, f.y - 2.0, 2.5, 4.0), Color(1, 1, 1, 0.12))

	# Beine (von den Stiefeln zur Hüfte, im Anschlag gebeugt)
	draw_set_transform(Vector2.ZERO, 0.0)
	for f: Vector2 in [foot_l, foot_r]:
		var hip: Vector2 = _to_screen(Vector2(0, 3.5 * signf(f.y)), _hip_z())
		var foot: Vector2 = _to_screen(f, 1.5)
		var knee: Vector2 = _to_screen(Vector2(f.x * 0.5 + 2.5 * _aim_blend, f.y * 0.8), _hip_z() * 0.5)
		for seg: Array in [[foot, knee], [knee, hip]]:
			draw_line(seg[0], seg[1], OUTLINE_COL, 6.0)
			draw_line(seg[0], seg[1], TROUSERS, 4.5)
		draw_line(foot + Vector2(-1.0, 0), knee + Vector2(-1.0, 0), Color(1, 1, 1, 0.1), 1.2)

	# Was zeigt nach hinten (oben am Bildschirm) und wird zuerst gezeichnet?
	var gun_dir: float = _facing + float(_gun_pose().rot)
	var gun_behind: bool = sin(gun_dir) < -0.1
	if gun_behind:
		_draw_gun_and_arms()
	else:
		_draw_backpack()
	_draw_torso()
	if gun_behind:
		_draw_backpack()
	else:
		_draw_gun_and_arms()
	_draw_head()
	# Zielhilfe: feiner Laserpunkt-Strahl im Anschlag
	draw_set_transform(Vector2.ZERO, 0.0)
	if _aim_blend > 0.5 and not reloading:
		var from: Vector2 = muzzle_position() - global_position
		var to: Vector2 = _target - global_position
		draw_line(from, to, Color(LASER, 0.12 * _aim_blend), 1.0)
		draw_circle(to, 1.8, Color(LASER, 0.6 * _aim_blend))


func _draw_torso() -> void:
	# Oberkörper als Körper zwischen Hüft- und Schulter-Ellipse (konvexe Hülle);
	# im Anschlag nach vorne gebeugt
	var lean: float = 3.0 * _aim_blend
	var hip: Transform2D = _plane(_hip_z(), Vector2(0.55, 0.8))
	var top: Transform2D = _plane(_shoulder_z(), Vector2(0.62, 1.0)) * Transform2D(0.0, Vector2(lean / 0.62, 0))
	var pts: PackedVector2Array = PackedVector2Array()
	var top_pts: PackedVector2Array = PackedVector2Array()
	for n: int in 20:
		var v: Vector2 = Vector2.from_angle(TAU * n / 20.0) * 11.0
		pts.append(hip * v)
		var tv: Vector2 = top * (v * 12.0 / 11.0)
		pts.append(tv)
		top_pts.append(tv)
	draw_set_transform(Vector2.ZERO, 0.0)
	draw_colored_polygon(Geometry2D.convex_hull(pts), OLIVE_DARK)
	# Gürtel
	draw_set_transform_matrix(_plane(_hip_z() + 1.5, Vector2(0.56, 0.82)))
	draw_arc(Vector2.ZERO, 11.0, 0.15 * PI, 0.85 * PI if sin(_facing) < 0.0 else 1.15 * PI, 16, Color(0.16, 0.14, 0.1), 2.2 / ellipse_ratio)
	# Schultern (Oberseite)
	draw_set_transform(Vector2.ZERO, 0.0)
	draw_colored_polygon(top_pts, OLIVE)
	draw_set_transform_matrix(top)
	draw_circle(Vector2(-2, -3), 6.0, Color(1, 1, 1, 0.08))
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.3), false, 1.0)


func _draw_backpack() -> void:
	# Rucksack als Quader: dunkle Hülle, darauf die helle Oberseite
	var lean: float = 3.0 * _aim_blend
	var rect: Rect2 = Rect2(-14, -6, 7, 12)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var lo: Transform2D = _plane(_hip_z() + 3.0)
	var hi: Transform2D = _plane(_shoulder_z() + 0.5) * Transform2D(0.0, Vector2(lean, 0))
	var pts: PackedVector2Array = PackedVector2Array()
	var top_pts: PackedVector2Array = PackedVector2Array()
	for c: Vector2 in corners:
		pts.append(lo * c)
		pts.append(hi * c)
		top_pts.append(hi * c)
	draw_set_transform(Vector2.ZERO, 0.0)
	draw_colored_polygon(Geometry2D.convex_hull(pts), OLIVE_DARK.darkened(0.3))
	draw_colored_polygon(top_pts, OLIVE_DARK)
	top_pts.append(top_pts[0])
	draw_polyline(top_pts, Color(0, 0, 0, 0.35), 1.0)


func _draw_gun_and_arms() -> void:
	var gx: Transform2D = _gun_xform()
	var t: float = _reload_t / reload_time if reloading else -1.0
	# Gewehr
	draw_set_transform_matrix(gx)
	# Laser-Gewehr: kantiger Körper, Kühlrippen, leuchtende Energieleitung
	draw_rect(Rect2(2, 0.5, 6, 4), Color(0.2, 0.21, 0.24))  # Schaft
	draw_rect(Rect2(7, 0.2, 15, 4.6), GUN)  # Gehäuse
	draw_rect(Rect2(22, 1.2, 9, 2.6), Color(0.16, 0.17, 0.2))  # Lauf
	for rib: int in 3:
		draw_rect(Rect2(23.0 + rib * 2.6, 0.6, 1.2, 3.8), Color(0.3, 0.32, 0.36))
	draw_line(Vector2(8, 1.0), Vector2(21, 1.0), Color(LASER, 0.9), 0.9)  # Energieleitung
	draw_circle(Vector2(31, 2.5), 1.6, LASER.lightened(0.4))  # Emitter
	draw_line(Vector2(7, 0.4), Vector2(30, 0.4), Color(1, 1, 1, 0.15), 0.6)  # Glanz
	# Magazin: steckt, fällt heraus oder fehlt während des Nachladens
	if t < 0.0 or t > 0.72:
		draw_rect(Rect2(MAG_POS.x - 1.5, MAG_POS.y - 2.0, 3, 4), MAG)
		draw_rect(Rect2(MAG_POS.x - 0.5, MAG_POS.y - 1.5, 1, 3), Color(CELL_GLOW, 0.4 + 0.6 * float(ammo) / float(magazine_size)))
	elif t < 0.25:
		var drop: float = t / 0.25
		draw_rect(Rect2(MAG_POS.x - 1.5, MAG_POS.y - 2.0 + drop * 7.0, 3, 4), Color(MAG, 1.0 - drop * 0.6))
	if _flash_time > 0.0:
		var m: Vector2 = MUZZLE + Vector2(1, 0)
		draw_circle(m, 6.0, Color(LASER, 0.35))
		draw_circle(m, 3.0, Color(1.0, 0.85, 0.8, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0)

	# Hände: rechte am Griff, linke am Vorderschaft (beim Nachladen zum Gürtel)
	var hand_r: Vector2 = gx * GRIP
	var hand_l: Vector2 = gx * FOREGRIP
	var carrying: bool = false
	if t >= 0.0:
		var belt: Vector2 = _to_screen(Vector2(3.0, -9.0), _hip_z() + 2.0)
		var mag_slot: Vector2 = gx * (MAG_POS + Vector2(0, 2))
		if t < 0.3:
			hand_l = hand_l.lerp(mag_slot, t / 0.3)
		elif t < 0.5:
			hand_l = mag_slot.lerp(belt, (t - 0.3) / 0.2)
		elif t < 0.72:
			hand_l = belt.lerp(mag_slot, (t - 0.5) / 0.22)
			carrying = true
		elif t < 0.85:
			hand_l = mag_slot.lerp(gx * FOREGRIP, (t - 0.72) / 0.13)
		else:
			hand_l = gx * FOREGRIP
	var sh_r: Vector2 = _to_screen(Vector2(1.0, 8.0), _shoulder_z() - 1.0)
	var sh_l: Vector2 = _to_screen(Vector2(1.0, -8.0), _shoulder_z() - 1.0)
	for arm: Array in [[sh_r, hand_r], [sh_l, hand_l]]:
		var a: Vector2 = arm[0]
		var b: Vector2 = arm[1]
		# Ellbogen leicht nach aussen und unten
		var elbow: Vector2 = (a + b) * 0.5 + (b - a).orthogonal().normalized() * 2.0 * signf((a - global_position).x + 0.01) + Vector2(0, 2)
		draw_line(a, elbow, OLIVE_DARK, 4.5)
		draw_line(elbow, b, OLIVE_DARK, 4.0)
	if carrying:
		draw_set_transform(hand_l, _facing * 0.5, Vector2.ONE)
		draw_rect(Rect2(-1.5, -1.0, 3.0, 5.0), MAG)
		draw_set_transform(Vector2.ZERO, 0.0)
	draw_circle(hand_r, 2.7, GLOVE)
	draw_circle(hand_l, 2.7, GLOVE)


func _draw_head() -> void:
	var lean: Vector2 = _to_screen(Vector2(3.0 * _aim_blend, 0.0), 0.0)
	var head: Vector2 = _to_screen(Vector2(1.0, 0.0), _head_z()) + lean
	draw_set_transform(Vector2.ZERO, 0.0)
	# Gesicht (nur sichtbar, wenn er nach unten schaut)
	if sin(_facing) > -0.2:
		var face: Vector2 = _to_screen(Vector2(5.0, 0.0), _head_z() - 4.0) + lean
		draw_circle(face, 4.0, SKIN)
	# Helm als Kugel mit Verlauf, Rand und Kinnriemen
	draw_set_transform(head + Vector2(0, 2.5), 0.0, Vector2(1.0, ellipse_ratio))
	draw_circle(Vector2.ZERO, 8.6, HELMET.darkened(0.35))
	draw_set_transform(Vector2.ZERO, 0.0)
	var steps: int = 6
	for n: int in steps:
		var s: float = float(n) / float(steps - 1)
		draw_circle(head + Vector2(-2.2, -2.6) * s, lerpf(7.5, 2.0, s), HELMET.darkened(0.15).lerp(HELMET.lightened(0.3), s))
	draw_set_transform(head + Vector2(0, 3.0), 0.0, Vector2(1.0, ellipse_ratio))
	draw_arc(Vector2.ZERO, 8.3, 0.1, PI - 0.1, 16, HELMET.darkened(0.45), 1.6)
	draw_set_transform(Vector2.ZERO, 0.0)
	draw_circle(head + Vector2(-2.0, -2.5), 3.0, Color(1, 1, 1, 0.14))
	draw_circle(head, 7.5, Color(0, 0, 0, 0.35), false, 1.0)
