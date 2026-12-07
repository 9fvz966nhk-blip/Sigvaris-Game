extends Node2D
## Hallenboden mit Maschinenreihen, gelben Gangmarkierungen, Laufweg zu den Garnregalen und Wänden.

@export var hall: Rect2 = Rect2(10, 26, 1900, 980)
## Laufweg hinter der oberen Reihe (vor den Regalen).
@export var back_walk: Rect2 = Rect2(290, 186, 1340, 108)
@export var top_row_y: float = 330.0
@export var bottom_row_y: float = 840.0
@export var aisle_top: float = 422.0
@export var aisle_bottom: float = 684.0


func _draw() -> void:
	# Wand
	draw_rect(hall.grow(10.0), Color(0.35, 0.36, 0.38))
	# Epoxid-Boden mit Fugen
	draw_rect(hall, Color(0.74, 0.76, 0.73))
	var grid := Color(0.0, 0.0, 0.0, 0.07)
	var x: float = hall.position.x
	while x < hall.end.x:
		draw_line(Vector2(x, hall.position.y), Vector2(x, hall.end.y), grid, 1.0)
		x += 80.0
	var y: float = hall.position.y
	while y < hall.end.y:
		draw_line(Vector2(hall.position.x, y), Vector2(hall.end.x, y), grid, 1.0)
		y += 80.0
	# Maschinenfelder etwas dunkler
	var pad := Color(0.64, 0.66, 0.64)
	draw_rect(Rect2(170, hall.position.y, 1580, aisle_top - hall.position.y - 6.0), pad)
	draw_rect(Rect2(170, aisle_bottom + 6.0, 1580, hall.end.y - aisle_bottom - 6.0), pad)
	# Laufweg hinten zu den Garnregalen, gelb eingefasst
	var yellow := Color(0.95, 0.78, 0.1)
	draw_rect(back_walk, Color(0.74, 0.76, 0.73))
	draw_rect(back_walk, Color(yellow, 0.8), false, 3.0)
	# Gelbe Gangmarkierung
	draw_line(Vector2(hall.position.x, aisle_top), Vector2(hall.end.x, aisle_top), yellow, 5.0)
	draw_line(Vector2(hall.position.x, aisle_bottom), Vector2(hall.end.x, aisle_bottom), yellow, 5.0)
	# Laufrichtungspfeile in der Gangmitte
	var mid: float = (aisle_top + aisle_bottom) * 0.5
	var arrow := Color(1, 1, 1, 0.35)
	for i in 8:
		var ax: float = 330.0 + i * 180.0
		draw_line(Vector2(ax - 30, mid), Vector2(ax + 20, mid), arrow, 6.0)
		draw_colored_polygon(PackedVector2Array([Vector2(ax + 34, mid), Vector2(ax + 14, mid - 14), Vector2(ax + 14, mid + 14)]), arrow)
