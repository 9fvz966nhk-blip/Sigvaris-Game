class_name Crate
extends Node2D
## Zerstörbare Holzkiste aus 8 × 8 Zellen. Explosionen fressen nur die
## zugewandte Seite weg, weil Zellen dahinter abgeschattet werden.

@export var cells_x: int = 8
@export var cells_y: int = 8
@export var cell_size: float = 11.0
## Grundschaden einer Explosion direkt an der Zelle.
@export var blast_damage: float = 2.4
## Faktor pro lebender Zelle zwischen Explosion und Ziel.
@export var occlusion_factor: float = 0.42
## Schrittweite der Abschattungsprüfung in Pixeln.
@export var occlusion_step: float = 3.0
@export var bullet_damage: float = 0.34
## Sichtbare Höhe der Kiste in Pixeln (schräge Ansicht).
@export var box_height: float = 16.0

var hp: PackedFloat32Array = PackedFloat32Array()
var alive: Array[bool] = []
## Kollision pro Zelle, damit der Spieler nicht durch die Kiste läuft.
var _shapes: Array[CollisionShape2D] = []

const FRAME: Color = Color(0.40, 0.26, 0.13)
const STRUT: Color = Color(0.47, 0.31, 0.16)
const PLANK: Color = Color(0.64, 0.46, 0.26)
const FRESH: Color = Color(0.95, 0.83, 0.6)
const OUTLINE: Color = Color(0.2, 0.12, 0.05, 0.9)


func _ready() -> void:
	add_to_group("ray_targets")
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = 2  # nicht Layer 1, damit Geschosse die Zellen selbst prüfen
	add_child(body)
	for idx: int in cells_x * cells_y:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(cell_size, cell_size)
		cs.shape = rect
		cs.position = cell_center(idx)
		body.add_child(cs)
		_shapes.append(cs)
	Game.explosion_happened.connect(_on_explosion)
	Game.reset_requested.connect(reset)
	reset()


func reset() -> void:
	var n: int = cells_x * cells_y
	hp.resize(n)
	hp.fill(1.0)
	alive.resize(n)
	alive.fill(true)
	_sync_shapes()
	queue_redraw()


func _sync_shapes() -> void:
	for idx: int in _shapes.size():
		_shapes[idx].set_deferred("disabled", not alive[idx])


func _half_size() -> Vector2:
	return Vector2(cells_x, cells_y) * cell_size * 0.5


## Zelle an einem lokalen Punkt oder -1.
func cell_at(local: Vector2) -> int:
	var q: Vector2 = (local + _half_size()) / cell_size
	var i: int = floori(q.x)
	var j: int = floori(q.y)
	if i < 0 or j < 0 or i >= cells_x or j >= cells_y:
		return -1
	return j * cells_x + i


func cell_center(idx: int) -> Vector2:
	var i: int = idx % cells_x
	var j: int = floori(float(idx) / float(cells_x))
	return Vector2(i + 0.5, j + 0.5) * cell_size - _half_size()


func alive_count() -> int:
	return alive.count(true)


## Für Geschosse: erste lebende Zelle auf der Strecke (Weltkoordinaten).
func ray_hit(from: Vector2, to: Vector2) -> Dictionary:
	var a: Vector2 = to_local(from)
	var b: Vector2 = to_local(to)
	var box: Rect2 = Rect2(-_half_size(), _half_size() * 2.0)
	var seg: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(1.0)
	if not box.intersects(seg):
		return {}
	var length: float = a.distance_to(b)
	var steps: int = maxi(ceili(length / 1.5), 1)
	for k: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(k) / float(steps))
		var idx: int = cell_at(p)
		if idx >= 0 and alive[idx]:
			return {"position": to_global(p), "cell": idx}
	return {}


func take_bullet(pos: Vector2, dir: Vector2, data: Dictionary) -> void:
	var idx: int = data.get("cell", -1)
	if idx < 0 or not alive[idx]:
		return
	hp[idx] -= bullet_damage
	var count: int = 1
	if hp[idx] <= 0.0:
		alive[idx] = false
		count = 3
	_sync_shapes()
	Game.splinters_requested.emit(pos, pos - dir * 12.0, count, 1.0)
	Game.sparks_requested.emit(pos, -dir, 5)
	queue_redraw()


func _on_explosion(pos: Vector2, radius: float) -> void:
	var p: Vector2 = to_local(pos)
	var n: int = cells_x * cells_y
	var damage: PackedFloat32Array = PackedFloat32Array()
	damage.resize(n)
	damage.fill(0.0)
	var any: bool = false
	# 1) Alle Schäden berechnen (Zustand vor der Explosion)
	for idx: int in n:
		if not alive[idx]:
			continue
		var c: Vector2 = cell_center(idx)
		var d: float = p.distance_to(c)
		if d >= radius:
			continue
		var dmg: float = (1.0 - d / radius) * blast_damage
		# Abschattung: verschiedene lebende Zellen zwischen Explosion und Zelle
		var blockers: Dictionary = {}
		var dir: Vector2 = (c - p) / maxf(d, 0.001)
		var s: float = occlusion_step
		while s < d:
			var other: int = cell_at(p + dir * s)
			if other >= 0 and other != idx and alive[other]:
				blockers[other] = true
			s += occlusion_step
		dmg *= pow(occlusion_factor, blockers.size())
		damage[idx] = dmg
		any = any or dmg > 0.0
	if not any:
		return
	# 2) Dann anwenden
	for idx: int in n:
		if damage[idx] <= 0.0:
			continue
		hp[idx] -= damage[idx]
		if hp[idx] <= 0.0:
			alive[idx] = false
			Game.splinters_requested.emit(to_global(cell_center(idx)), pos, 3, damage[idx])
	_sync_shapes()
	queue_redraw()


func _cell_color(i: int, j: int) -> Color:
	var col: Color
	if i == 0 or j == 0 or i == cells_x - 1 or j == cells_y - 1:
		col = FRAME
	else:
		# Bretter in waagerechten Zweierreihen mit leicht anderem Braunton
		var plank: int = j >> 1
		var v: float = fposmod(sin(float(plank) * 12.9898 + 3.1) * 43758.5453, 1.0)
		col = PLANK.darkened(v * 0.12).lightened((1.0 - v) * 0.05)
	return col


func _draw() -> void:
	var hs: Vector2 = _half_size()
	var cs: float = cell_size
	var h: float = box_height
	# Schatten am Boden nach rechts unten (Licht von links oben)
	for idx: int in alive.size():
		if alive[idx]:
			var c: Vector2 = cell_center(idx)
			var base: Rect2 = Rect2(c - Vector2(cs, cs) * 0.5 + Vector2(h * 0.6, 3), Vector2(cs, cs))
			draw_rect(base, Color(0, 0, 0, 0.2))
	# Reihe für Reihe von hinten nach vorne: Deckfläche (um h angehoben) und
	# sichtbare Vorderseite, wenn davor nichts mehr steht.
	for j: int in cells_y:
		for i: int in cells_x:
			var idx: int = j * cells_x + i
			if not alive[idx]:
				continue
			var top: Rect2 = Rect2(Vector2(i, j) * cs - hs - Vector2(0, h), Vector2(cs, cs))
			var col: Color = _cell_color(i, j).darkened((1.0 - clampf(hp[idx], 0.0, 1.0)) * 0.4)
			var front_open: bool = j == cells_y - 1 or not alive[idx + cells_x]
			if front_open:
				var outer: bool = j == cells_y - 1
				var side_col: Color = col.darkened(0.32) if outer else FRESH.darkened(0.25)
				var side: Rect2 = Rect2(top.position.x, top.end.y, cs, h)
				draw_rect(side, side_col)
				# unten dunkler (Kontaktschatten)
				draw_rect(Rect2(side.position.x, side.position.y + h * 0.55, cs, h * 0.45), Color(0, 0, 0, 0.12))
				draw_rect(Rect2(side.position.x, side.position.y, cs, 1.0), Color(1, 1, 1, 0.1))
				# Bretterfugen auf der Seite
				var lines: Color = Color(0.15, 0.08, 0.03, 0.35) if outer else Color(0.45, 0.3, 0.15, 0.4)
				draw_line(Vector2(side.position.x, side.position.y + h * 0.5), Vector2(side.end.x, side.position.y + h * 0.5), lines, 1.0)
				if outer and (i == 0 or i == cells_x - 1):
					draw_rect(side, Color(0, 0, 0, 0.15))
				draw_line(Vector2(side.position.x, side.end.y), side.end, OUTLINE, 1.2)
				# senkrechte Kante, wenn links/rechts davon keine Vorderseite weiterläuft
				if i == 0 or not alive[idx - 1]:
					draw_line(side.position, Vector2(side.position.x, side.end.y), OUTLINE, 1.0)
				if i == cells_x - 1 or not alive[idx + 1]:
					draw_line(Vector2(side.end.x, side.position.y), side.end, OUTLINE, 1.0)
			draw_rect(top, col)
			# Feine Maserung
			var g1: float = 2.5 + fposmod(float(j * 7 + 3), 5.0)
			draw_line(Vector2(top.position.x, top.position.y + g1), Vector2(top.end.x, top.position.y + g1 + 0.4), Color(0.25, 0.14, 0.05, 0.22), 0.8)
			if (i + j) % 3 == 0:
				draw_line(Vector2(top.position.x + 2, top.position.y + 8.5), Vector2(top.end.x - 3, top.position.y + 8.2), Color(0.25, 0.14, 0.05, 0.16), 0.8)
			# Diagonale Streben als durchgehende Balken
			var inner: bool = i > 0 and j > 0 and i < cells_x - 1 and j < cells_y - 1
			if inner and i == j:
				_strut(top.position, top.end, hp[idx])
			elif inner and i == cells_x - 1 - j:
				_strut(Vector2(top.end.x, top.position.y), Vector2(top.position.x, top.end.y), hp[idx])
			# Lichtkante oben/links am Rahmen und Nägel in den Ecken
			if j == 0:
				draw_line(top.position + Vector2(0, 0.8), Vector2(top.end.x, top.position.y + 0.8), Color(1, 1, 1, 0.22), 1.0)
			if i == 0:
				draw_line(top.position + Vector2(0.8, 0), Vector2(top.position.x + 0.8, top.end.y), Color(1, 1, 1, 0.16), 1.0)
			if (i == 0 or i == cells_x - 1) and (j == 0 or j == cells_y - 1):
				draw_circle(top.get_center(), 1.4, Color(0.55, 0.55, 0.55))
				draw_circle(top.get_center() + Vector2(-0.4, -0.4), 0.6, Color(0.9, 0.9, 0.9))
			# Fuge unter jeder zweiten Reihe
			if j % 2 == 1 and j < cells_y - 1:
				draw_line(Vector2(top.position.x, top.end.y), Vector2(top.end.x, top.end.y), Color(0.2, 0.11, 0.04, 0.45), 1.0)
			# Kanten: aussen dunkle Kontur, freigelegt helles frisches Holz
			_edge(top.position, Vector2(top.end.x, top.position.y), i, j - 1)
			_edge(Vector2(top.position.x, top.end.y), top.end, i, j + 1)
			_edge(top.position, Vector2(top.position.x, top.end.y), i - 1, j)
			_edge(Vector2(top.end.x, top.position.y), top.end, i + 1, j)


func _strut(a: Vector2, b: Vector2, cell_hp: float) -> void:
	var col: Color = STRUT.darkened((1.0 - clampf(cell_hp, 0.0, 1.0)) * 0.4)
	var n: Vector2 = (b - a).orthogonal().normalized()
	draw_line(a + n * 0.6, b + n * 0.6, Color(0, 0, 0, 0.25), 6.0)
	draw_line(a, b, col, 5.0)
	draw_line(a - n * 1.8, b - n * 1.8, Color(1, 1, 1, 0.12), 1.0)


func _edge(a: Vector2, b: Vector2, ni: int, nj: int) -> void:
	if ni < 0 or nj < 0 or ni >= cells_x or nj >= cells_y:
		draw_line(a, b, OUTLINE, 1.2)
	elif not alive[nj * cells_x + ni]:
		draw_line(a, b, FRESH, 1.5)
