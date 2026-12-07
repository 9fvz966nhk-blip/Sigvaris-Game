extends SceneTree
var main: Node
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 240:
		root.get_viewport().get_texture().get_image().save_png("/tmp/sh/intro.png")
		return true
	return false
