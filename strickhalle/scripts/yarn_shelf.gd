class_name YarnShelf
extends Node2D
## Garnregal für eine Farbe, steht hinter der oberen Maschinenreihe.
## Ursprung = Mitte der Grundfläche. Gezeichnet in der Schrägansicht (Höhe nach oben).

## Farbe (Index in Game.YARN_COLORS).
@export var color_index: int = 0
@export var width: float = 140.0
@export var depth: float = 34.0
@export var height: float = 96.0
## Abstand des Standplatzes vor dem Regal.
@export var stand_distance: float = 38.0

var highlighted: bool = false
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	add_to_group("shelves")


func yarn_color() -> Color:
	return Game.yarn_color(color_index)


func title() -> String:
	return "Regal " + Game.yarn_name(color_index)


## Hier steht der Arbeiter zum Garn nehmen.
func stand_point() -> Vector2:
	return global_position + Vector2(0.0, depth * 0.5 + stand_distance)


func hit_test(world: Vector2) -> bool:
	var l: Vector2 = world - global_position
	return Rect2(-width * 0.5 - 4.0, -depth * 0.5 - height - 28.0, width + 8.0, height + depth + 34.0).has_point(l)


func set_highlight(on: bool) -> void:
	if on != highlighted:
		highlighted = on
		queue_redraw()


func _draw() -> void:
	var c: Color = yarn_color()
	var w: float = width
	var hd: float = depth * 0.5
	var frame := Color(0.25, 0.35, 0.55)
	var frame_dark := Color(0.17, 0.24, 0.4)
	var board := Color(0.78, 0.6, 0.38)
	# Schatten
	draw_rect(Rect2(-w * 0.5 + 6.0, -hd + 4.0, w, depth), Color(0, 0, 0, 0.15))
	# Rückwand (Lochblech)
	draw_rect(Rect2(-w * 0.5, -hd - height, w, height), Color(0.55, 0.58, 0.6))
	for yy in range(int(-hd - height + 6.0), int(-hd), 8):
		for xx in range(int(-w * 0.5 + 6.0), int(w * 0.5), 10):
			draw_rect(Rect2(xx, yy, 2, 2), Color(0.42, 0.45, 0.48))
	# Drei Fachböden mit Spulen, unten nach oben
	var levels: Array[float] = [4.0, 36.0, 68.0]
	for li in levels.size():
		var h: float = levels[li]
		# Boden als flacher Quader (Deckfläche + Kante)
		draw_rect(Rect2(-w * 0.5, -hd - h, w, depth), board)
		draw_rect(Rect2(-w * 0.5, hd - h, w, 4.0), board.darkened(0.25))
		# Spulen stehen in zwei Reihen (hinten zuerst zeichnen)
		for row in 2:
			var yb: float = -hd + 8.0 + row * 14.0 - h
			for k in 6:
				var x: float = -w * 0.5 + 14.0 + k * 22.4 + (6.0 if row == 0 else 0.0)
				if x > w * 0.5 - 8.0:
					continue
				_cone(Vector2(x, yb), c)
	# Pfosten vorne
	for px in [-w * 0.5, w * 0.5 - 5.0]:
		draw_rect(Rect2(px, hd - height - depth, 5.0, height + depth), frame)
		draw_rect(Rect2(px + 3.0, hd - height - depth, 2.0, height + depth), frame_dark)
	# Querträger oben
	draw_rect(Rect2(-w * 0.5, -hd - height, w, 5.0), frame)
	# Farbschild oben
	var sign := Rect2(-46.0, -hd - height - 24.0, 92.0, 20.0)
	draw_rect(sign, Color(0.12, 0.13, 0.15, 0.95))
	draw_rect(Rect2(sign.position + Vector2(4, 4), Vector2(12, 12)), c)
	draw_string(_font, sign.position + Vector2(18, 15), Game.yarn_name(color_index).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, sign.size.x - 22.0, 14, Color(0.95, 0.78, 0.1))
	if highlighted:
		draw_rect(Rect2(-w * 0.5 - 5.0, -hd - height - 28.0, w + 10.0, height + depth + 32.0), Color(1.0, 0.9, 0.2, 0.95), false, 3.0)


## Garnkone (Fusspunkt p).
func _cone(p: Vector2, c: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(-8, 0), p + Vector2(8, 0), p + Vector2(4.5, -20), p + Vector2(-4.5, -20)])
	draw_colored_polygon(pts, c)
	draw_rect(Rect2(p.x + 2.0, p.y - 20.0, 3.0, 20.0), Color(c.darkened(0.25), 0.7))
	draw_rect(Rect2(p.x - 6.0, p.y - 20.0, 3.0, 20.0), Color(c.lightened(0.25), 0.6))
	draw_rect(Rect2(p.x - 1.5, p.y - 25.0, 3.0, 6.0), Color(0.93, 0.9, 0.82))
