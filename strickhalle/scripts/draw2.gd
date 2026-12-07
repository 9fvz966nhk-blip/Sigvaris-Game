class_name Draw2
## Zeichenhilfen, die der Compatibility-Renderer bündeln kann (draw_primitive statt Polygonen).
## Ein draw_colored_polygon / draw_circle / draw_polyline kostet je einen eigenen Draw-Call,
## draw_primitive (bis 4 Punkte) und draw_line werden zusammengefasst. Wichtig für den Browser am PC.


## Gefülltes Polygon (konvex) als Dreiecksfächer aus Primitiven.
static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var n: int = pts.size()
	if n < 3:
		return
	var cols := PackedColorArray([col, col, col, col])
	var empty := PackedVector2Array()
	if n <= 4:
		ci.draw_primitive(pts, cols.slice(0, n), empty)
		return
	var i: int = 1
	while i < n - 1:
		if i + 2 < n:
			ci.draw_primitive(PackedVector2Array([pts[0], pts[i], pts[i + 1], pts[i + 2]]), cols, empty)
			i += 2
		else:
			ci.draw_primitive(PackedVector2Array([pts[0], pts[i], pts[i + 1]]), cols.slice(0, 3), empty)
			i += 1


## Gefüllte Ellipse; Segmentzahl richtet sich nach der Grösse.
static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var n: int = clampi(int(maxf(rx, ry) * 0.9), 8, 24)
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var a: float = TAU * float(i) / float(n)
		pts[i] = c + Vector2(cos(a) * rx, sin(a) * ry)
	poly(ci, pts, col)


static func circle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ellipse(ci, c, r, r, col)


## Linienzug aus einzelnen (bündelbaren) Linien.
static func polyline(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float = -1.0) -> void:
	for i in pts.size() - 1:
		line(ci, pts[i], pts[i + 1], col, width)


## Kreisbogen aus Linien.
static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, width: float = -1.0) -> void:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	polyline(ci, pts, col, width)


## Rechteck als Primitive (bündelt zusammen mit poly/ellipse); filled=false zeichnet den Rand.
static func rect(ci: CanvasItem, r: Rect2, col: Color, filled: bool = true, width: float = -1.0) -> void:
	if filled:
		ci.draw_primitive(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([col, col, col, col]), PackedVector2Array())
		return
	var w: float = maxf(width, 1.0)
	var h: float = w * 0.5
	# Rand aus vier schmalen Rechtecken
	rect(ci, Rect2(r.position.x - h, r.position.y - h, r.size.x + w, w), col)
	rect(ci, Rect2(r.position.x - h, r.end.y - h, r.size.x + w, w), col)
	rect(ci, Rect2(r.position.x - h, r.position.y + h, w, r.size.y - w), col)
	rect(ci, Rect2(r.end.x - h, r.position.y + h, w, r.size.y - w), col)


## Linie als Primitive (Viereck), bündelt mit den anderen Formen.
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float = 1.0) -> void:
	var d: Vector2 = b - a
	if d.length_squared() < 0.0001:
		return
	var n: Vector2 = d.normalized().orthogonal() * maxf(width, 1.0) * 0.5
	ci.draw_primitive(PackedVector2Array([a + n, b + n, b - n, a - n]), PackedColorArray([col, col, col, col]), PackedVector2Array())
