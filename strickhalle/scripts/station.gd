class_name Station
extends Node2D
## Warenabgabe (Ware abliefern, links) oder Werkstatt des Technikers (rechts) am Ende des Gangs.
## YARN_STORE (altes Sammellager) wird nicht mehr benutzt, Garn kommt aus den Farbregalen.

enum Kind { YARN_STORE, SHIPPING, WORKSHOP }

@export var kind: Kind = Kind.YARN_STORE
@export var size: Vector2 = Vector2(150, 300)

## Abgelieferte Stück (nur Warenausgang), steuert die Stapel-Grafik.
var stored: int = 0
var highlighted: bool = false
var _font: Font

const YARN_COLORS: Array[Color] = [
	Color(0.85, 0.3, 0.3), Color(0.3, 0.5, 0.85), Color(0.95, 0.95, 0.92),
	Color(0.2, 0.2, 0.22), Color(0.4, 0.7, 0.4), Color(0.9, 0.7, 0.3),
]


func _ready() -> void:
	_font = ThemeDB.fallback_font
	add_to_group("stations")


func get_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)


func title() -> String:
	match kind:
		Kind.YARN_STORE:
			return "Garnlager"
		Kind.WORKSHOP:
			return "Werkstatt"
	return "Warenabgabe"


func add_goods(n: int) -> void:
	stored += n
	queue_redraw()


func set_highlight(on: bool) -> void:
	if on != highlighted:
		highlighted = on
		queue_redraw()


func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	Draw2.rect(self, r, Color(0.62, 0.64, 0.6))
	# Schraffierte Abstellfläche
	var stripe := Color(0.95, 0.78, 0.1, 0.8)
	Draw2.rect(self, r, stripe, false, 4.0)
	match kind:
		Kind.YARN_STORE:
			_draw_yarn_store(r)
		Kind.WORKSHOP:
			_draw_workshop(r)
		_:
			_draw_shipping(r)
	Draw2.rect(self, Rect2(r.position.x, r.position.y - 30.0, r.size.x, 26.0), Color(0.12, 0.13, 0.15, 0.9))
	draw_string(_font, Vector2(r.position.x, r.position.y - 11.0), title().to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, stripe)
	if highlighted:
		Draw2.rect(self, r.grow(6.0), Color(1.0, 0.9, 0.2, 0.9), false, 3.0)


const K := 0.55


func _box3d(pos: Vector2, w: float, dpt: float, h: float, front: Color, top: Color, edge: Color) -> Rect2:
	## Quader mit Fusspunkt-Mitte pos. Gibt die Deckfläche zurück.
	var fr := Rect2(pos.x - w * 0.5, pos.y + dpt * 0.5 - h, w, h)
	var tp := Rect2(pos.x - w * 0.5, pos.y - dpt * 0.5 - h, w, dpt)
	Draw2.rect(self, Rect2(fr.position + Vector2(8, 2), fr.size), Color(0, 0, 0, 0.12))
	Draw2.rect(self, fr, front)
	Draw2.rect(self, tp, top)
	Draw2.rect(self, fr, edge, false, 1.0)
	Draw2.rect(self, tp, edge, false, 1.0)
	return tp


func _draw_yarn_store(r: Rect2) -> void:
	# Garnkartons in Reihen von hinten nach vorne, je zwei übereinander
	for row in 5:
		for col in 2:
			var foot := Vector2(r.position.x + 42.0 + col * 66.0, r.position.y + 40.0 + row * 50.0)
			var c: Color = YARN_COLORS[(row * 2 + col) % YARN_COLORS.size()]
			_box3d(foot, 60.0, 24.0, 22.0, Color(0.62, 0.48, 0.3), Color(0.72, 0.58, 0.38), Color(0.4, 0.3, 0.18))
			var tp: Rect2 = _box3d(foot + Vector2(0, -22), 60.0, 24.0, 22.0, Color(0.66, 0.52, 0.33), Color(0.76, 0.62, 0.42), Color(0.4, 0.3, 0.18))
			# Konen schauen oben aus dem offenen Karton
			for k in 3:
				var p: Vector2 = tp.position + Vector2(10.0 + k * 20.0, tp.size.y * 0.55)
				var cone := PackedVector2Array([p + Vector2(-7, 0), p + Vector2(7, 0), p + Vector2(4, -9), p + Vector2(-4, -9)])
				Draw2.poly(self, cone, c)
				Draw2.rect(self, Rect2(p.x + 1.0, p.y - 9.0, 3.0, 9.0), Color(c.darkened(0.3), 0.6))
				Draw2.rect(self, Rect2(p.x - 1.0, p.y - 12.0, 2.0, 4.0), Color(0.93, 0.9, 0.82))


func _draw_shipping(r: Rect2) -> void:
	# Paletten, die sich mit abgelieferter Ware füllen (1 Paket je 10 Stück)
	var packages: int = mini(stored / 10, 48)
	for pal in 3:
		var foot := Vector2(r.get_center().x, r.position.y + 50.0 + pal * 86.0)
		_box3d(foot, 120.0, 52.0, 8.0, Color(0.55, 0.42, 0.25), Color(0.72, 0.56, 0.35), Color(0.4, 0.3, 0.18))
		for layer in 2:
			for i in 8:
				var idx: int = pal * 16 + layer * 8 + i
				if idx >= packages:
					break
				var col: int = i % 4
				var row: int = i / 4
				var p := Vector2(foot.x - 42.0 + col * 28.0, foot.y - 13.0 + row * 26.0 - 8.0 - layer * 24.0)
				var tp: Rect2 = _box3d(p, 26.0, 22.0, 24.0, Color(0.78, 0.66, 0.46), Color(0.88, 0.78, 0.58), Color(0.55, 0.45, 0.3))
				Draw2.line(self, Vector2(tp.get_center().x, tp.position.y), Vector2(tp.get_center().x, tp.end.y), Color(0.75, 0.62, 0.4), 2.0)
	draw_string(_font, Vector2(r.position.x, r.end.y + 20.0), "%d Stück" % stored, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Color(0.1, 0.1, 0.1))


func _draw_workshop(r: Rect2) -> void:
	# Werkbank hinten, Werkzeugwand, Ersatzteilkisten, Tür zum Gang
	var bench: Rect2 = _box3d(Vector2(r.get_center().x + 10.0, r.position.y + 70.0), 110.0, 40.0, 30.0,
		Color(0.45, 0.32, 0.2), Color(0.62, 0.46, 0.3), Color(0.3, 0.2, 0.12))
	# Schraubstock und Werkzeug auf der Bank
	Draw2.rect(self, Rect2(bench.position.x + 8.0, bench.position.y + 6.0, 18.0, 10.0), Color(0.3, 0.35, 0.4))
	Draw2.rect(self, Rect2(bench.position.x + 40.0, bench.position.y + 14.0, 30.0, 4.0), Color(0.75, 0.2, 0.15))
	Draw2.rect(self, Rect2(bench.position.x + 76.0, bench.position.y + 8.0, 22.0, 6.0), Color(0.6, 0.62, 0.65))
	# Ersatzteilkisten
	for i in 3:
		var foot := Vector2(r.position.x + 40.0 + (i % 2) * 64.0, r.position.y + 150.0 + (i / 2) * 60.0)
		_box3d(foot, 52.0, 26.0, 24.0, Color(0.85, 0.45, 0.1), Color(0.95, 0.6, 0.25), Color(0.5, 0.25, 0.05))
	# Tür zum Gang (links)
	Draw2.rect(self, Rect2(r.position.x - 3.0, r.get_center().y - 30.0, 6.0, 60.0), Color(0.95, 0.78, 0.1))
	draw_string(_font, Vector2(r.position.x, r.end.y + 20.0), "Techniker", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Color(0.1, 0.1, 0.1))
