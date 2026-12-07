extends SceneTree
var main: Node
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main._on_start()
		main.elapsed = main.shift_minutes * 60.0 - 0.5
		main.delivered = 312
	if frame == 80:
		root.get_viewport().get_texture().get_image().save_png("/tmp/sh/end.png")
		return true
	return false
