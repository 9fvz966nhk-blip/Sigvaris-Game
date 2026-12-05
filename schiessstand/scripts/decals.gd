class_name Decals
extends Sprite2D
## Bodenschicht: Brandflecken, liegende Splitter und Hülsen werden in ein Image
## eingebrannt und als eine einzige Textur unter allem gezeichnet.

## Weltposition der linken oberen Ecke des Bildes.
@export var origin: Vector2 = Vector2(-120, -80)
@export var layer_size: Vector2i = Vector2i(1200, 700)

var _image: Image
var _texture: ImageTexture
var _dirty: bool = false
var _scorch_cache: Dictionary = {}


func _ready() -> void:
	centered = false
	position = origin
	_image = Image.create_empty(layer_size.x, layer_size.y, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	texture = _texture
	Game.stamp_rect_requested.connect(stamp_rect)
	Game.stamp_scorch_requested.connect(stamp_scorch)
	Game.reset_requested.connect(clear)


func clear() -> void:
	_image.fill(Color(0, 0, 0, 0))
	_dirty = true


func _process(_delta: float) -> void:
	if _dirty:
		_texture.update(_image)
		_dirty = false


## Gedrehtes Rechteck mit weicher Kante und heller Oberkante einbrennen.
func stamp_rect(center: Vector2, size: Vector2, angle: float, color: Color, edge_color: Color) -> void:
	var c: Vector2 = center - origin
	var half: Vector2 = size * 0.5
	var ext: float = half.length() + 1.0
	var x0: int = maxi(int(c.x - ext), 0)
	var x1: int = mini(int(c.x + ext) + 1, layer_size.x - 1)
	var y0: int = maxi(int(c.y - ext), 0)
	var y1: int = mini(int(c.y + ext) + 1, layer_size.y - 1)
	var cs: float = cos(-angle)
	var sn: float = sin(-angle)
	for py: int in range(y0, y1 + 1):
		for px: int in range(x0, x1 + 1):
			var dx: float = px + 0.5 - c.x
			var dy: float = py + 0.5 - c.y
			var lx: float = dx * cs - dy * sn
			var ly: float = dx * sn + dy * cs
			var cov: float = clampf(minf(half.x - absf(lx), half.y - absf(ly)) + 0.5, 0.0, 1.0)
			if cov <= 0.0:
				continue
			# Obere Kante (negative lokale y) heller
			var col: Color = edge_color if ly < -half.y + 0.9 else color
			col.a *= cov
			_image.set_pixel(px, py, _image.get_pixel(px, py).blend(col))
	_dirty = true


## Dunklen, weichen Brandfleck einbrennen.
func stamp_scorch(pos: Vector2, radius: float) -> void:
	var r: int = int(radius)
	if not _scorch_cache.has(r):
		_scorch_cache[r] = _make_scorch(r)
	var src: Image = _scorch_cache[r]
	var dst: Vector2i = Vector2i(pos - origin) - Vector2i(r, r)
	_image.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), dst)
	_dirty = true


func _make_scorch(r: int) -> Image:
	var img: Image = Image.create_empty(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = r
	for y: int in r * 2:
		for x: int in r * 2:
			var d: float = Vector2(x - r + 0.5, y - r + 0.5).length() / float(r)
			if d >= 1.0:
				continue
			var a: float = pow(1.0 - d, 1.4) * 0.6
			a *= rng.randf_range(0.82, 1.0)
			img.set_pixel(x, y, Color(0.08, 0.07, 0.06, a))
	return img
