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
		var h = main.get_node("HUD"); if h._intro: h._intro.queue_free(); h._intro = null
		var ms: Array = main.machines
		ms[3].box_count = 20; ms[3]._refresh_state()
		ms[14].yarn_left = 0; ms[14]._refresh_state()
		var p = main.get_node("Objects/Player")
		p.position = ms[3].get_service_point() + Vector2(-10, 40)
		main.get_node("Objects/Shipping").add_goods(190)
		p.yarn.append_array([0, 1, 4]); p.goods = 12; p._emit_cart()
		ms[7].start_fault(6); ms[7].mechanic_called = true
		main._mechanic.call_to(ms[7])

		p.facing = -PI/2; p._dir = Vector2(0.3, -1).normalized()
	if frame == 90:
		var p = main.get_node("Objects/Player")
		print("target:", p._target, " hint:", p._last_hint)
		var m = main.machines[3]
		p._serve_machine(m)
		print("after serve box=", m.box_count, " goods=", p.goods, " state=", m.state)
	if frame == 170:
		var p = main.get_node("Objects/Player")
		for sh in main.get_tree().get_nodes_in_group("shelves"):
			if sh.color_index == 3: p.position = sh.stand_point(); p._dir = Vector2(0.3, 1).normalized()
		p.say("Verdammte Sch#@%! Läuft nicht!", true)
		main.machines[2].start_fault(7)
		main.get_node("HUD").show_mechanic_dialog(main.machines[2])
	if frame == 200:
		root.get_viewport().get_texture().get_image().save_png("/tmp/sh/shot.png")
		return true
	return false
