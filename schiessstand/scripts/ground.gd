extends Node2D
## Betonboden mit Raster und Schiessbahn. Zeichnet nur, keine Logik.

@export var floor_color: Color = Color("#c9cbc6")
@export var grid_color: Color = Color(0.2, 0.21, 0.2, 0.16)
@export var grid_step: float = 40.0
@export var lane_y: float = 440.0
@export var lane_bottom_y: float = 490.0
@export var line_color: Color = Color(0.17, 0.18, 0.18, 0.9)

## Bereich weit über das 960×540-Feld hinaus, damit bei "expand" nichts leer bleibt.
const DRAW_RECT: Rect2 = Rect2(-800, -600, 2560, 1740)


func _draw() -> void:
	draw_rect(DRAW_RECT, floor_color)
	# Raster
	var x: float = DRAW_RECT.position.x
	while x <= DRAW_RECT.end.x:
		draw_line(Vector2(x, DRAW_RECT.position.y), Vector2(x, DRAW_RECT.end.y), grid_color, 1.0)
		x += grid_step
	var y: float = DRAW_RECT.position.y
	while y <= DRAW_RECT.end.y:
		draw_line(Vector2(DRAW_RECT.position.x, y), Vector2(DRAW_RECT.end.x, y), grid_color, 1.0)
		y += grid_step
	_draw_lane()


func _draw_lane() -> void:
	var left: float = DRAW_RECT.position.x
	var right: float = DRAW_RECT.end.x
	# Leicht dunklerer Streifen zwischen den Linien
	draw_rect(Rect2(left, lane_y, right - left, lane_bottom_y - lane_y), Color(0, 0, 0, 0.05))
	draw_line(Vector2(left, lane_y), Vector2(right, lane_y), line_color, 4.0)
	draw_line(Vector2(left, lane_bottom_y), Vector2(right, lane_bottom_y), line_color, 4.0)
	# Senkrechte Trenner
	var sx: float = 0.0
	while sx <= 960.0:
		draw_line(Vector2(sx, lane_y), Vector2(sx, lane_bottom_y), Color(line_color, 0.55), 2.0)
		sx += 160.0
	var font: Font = ThemeDB.fallback_font
	var labels: PackedStringArray = ["5 m", "10 m", "15 m"]
	for i: int in labels.size():
		var cx: float = 400.0 + 160.0 * i
		draw_string(font, Vector2(cx - 40.0, lane_y + 36.0), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 80.0, 14, Color(0.15, 0.15, 0.15, 0.8))
	draw_string(font, Vector2(0, lane_bottom_y + 38.0), "SHOOTING LANE ››", HORIZONTAL_ALIGNMENT_CENTER, 960.0, 34, Color(0.1, 0.1, 0.1, 0.18))
