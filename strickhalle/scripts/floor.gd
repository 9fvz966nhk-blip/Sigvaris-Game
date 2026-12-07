extends Node2D
## Hallenboden mit Maschinenreihen, gelben Gangmarkierungen, Laufweg zu den Garnregalen und Wänden.

@export var hall: Rect2 = Rect2(10, 96, 1900, 910)
## Laufweg unten (vor den Garnregalen) und die Verbindungen links und rechts.
@export var low_walk: Array[Rect2] = [Rect2(40, 870, 1840, 64), Rect2(40, 680, 110, 200), Rect2(1770, 680, 110, 200)]
@export var top_row_y: float = 330.0
@export var bottom_row_y: float = 840.0
@export var aisle_top: float = 422.0
@export var aisle_bottom: float = 684.0


func _draw() -> void:
	# Wand
	Draw2.rect(self, hall.grow(10.0), Color(0.35, 0.36, 0.38))
	# Epoxid-Boden mit Fugen
	Draw2.rect(self, hall, Color(0.74, 0.76, 0.73))
	var grid := Color(0.0, 0.0, 0.0, 0.07)
	var x: float = hall.position.x
	while x < hall.end.x:
		Draw2.line(self, Vector2(x, hall.position.y), Vector2(x, hall.end.y), grid, 1.0)
		x += 80.0
	var y: float = hall.position.y
	while y < hall.end.y:
		Draw2.line(self, Vector2(hall.position.x, y), Vector2(hall.end.x, y), grid, 1.0)
		y += 80.0
	# Maschinenfelder etwas dunkler
	var pad := Color(0.64, 0.66, 0.64)
	Draw2.rect(self, Rect2(170, hall.position.y, 1580, aisle_top - hall.position.y - 6.0), pad)
	Draw2.rect(self, Rect2(170, aisle_bottom + 6.0, 1580, hall.end.y - aisle_bottom - 6.0), pad)
	# Laufweg aussen herum zu den Garnregalen unten, gelb eingefasst
	var yellow := Color(0.95, 0.78, 0.1)
	for r in low_walk:
		Draw2.rect(self, r, Color(0.78, 0.8, 0.77))
	for r in low_walk:
		Draw2.rect(self, r, Color(yellow, 0.7), false, 3.0)
	for r in low_walk:
		Draw2.rect(self, r.grow(-2.0), Color(0.78, 0.8, 0.77))
	# Tür zur Werkstatt rechts (dort kommt der Techniker)
	var door := Rect2(hall.end.x - 4.0, 490.0, 14.0, 100.0)
	Draw2.rect(self, door, Color(0.85, 0.42, 0.08))
	Draw2.rect(self, Rect2(hall.end.x - 96.0, 466.0, 76.0, 20.0), Color(0.12, 0.13, 0.15, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(hall.end.x - 96.0, 481.0), "Werkstatt", HORIZONTAL_ALIGNMENT_CENTER, 76.0, 13, yellow)
	# Gelbe Gangmarkierung
	Draw2.line(self, Vector2(hall.position.x, aisle_top), Vector2(hall.end.x, aisle_top), yellow, 5.0)
	Draw2.line(self, Vector2(hall.position.x, aisle_bottom), Vector2(hall.end.x, aisle_bottom), yellow, 5.0)
	# Laufrichtungspfeile in der Gangmitte
	var mid: float = (aisle_top + aisle_bottom) * 0.5
	var arrow := Color(1, 1, 1, 0.35)
	for i in 8:
		var ax: float = 330.0 + i * 180.0
		Draw2.line(self, Vector2(ax - 30, mid), Vector2(ax + 20, mid), arrow, 6.0)
		Draw2.poly(self, PackedVector2Array([Vector2(ax + 34, mid), Vector2(ax + 14, mid - 14), Vector2(ax + 14, mid + 14)]), arrow)
