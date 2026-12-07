extends SceneTree
## Funktionstest: Reparieren per gehaltenem E, Garn am Farbregal holen/aufstecken, Ware abliefern.
var main: Node
var t := 0
var p
var ms: Array
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _physics_process(_d: float) -> bool:
	t += 1
	if t == 2:
		main._on_start()
		p = main.get_node("Objects/Player"); ms = main.machines
		for m in ms:
			m.faults_per_minute = 0.0
			m.fault_index = -1
			m._refresh_state()
		ms[5].start_fault(1)
		ms[12].yarn_left = 0; ms[12]._refresh_state()
		ms[12].box_count = 20; ms[12]._refresh_state()
		p.position = ms[5].get_service_point() + Vector2(0, 20)
		Input.action_press("interact")
	if t == 2 + 60 * 5:
		Input.action_release("interact")
		print("M06 nach 5 s halten: state=", ms[5].state, " (0=läuft)")
		for s in main.get_tree().get_nodes_in_group("shelves"):
			if s.color_index == ms[12].yarn_index: p.position = s.stand_point()
	if t == 2 + 60 * 5 + 3: Input.action_press("interact")
	if t == 2 + 60 * 5 + 5:
		Input.action_release("interact"); print("Garn auf Wagen: ", p.yarn)
		p.position = ms[12].get_service_point() + Vector2(0, -20)
	if t == 320:
		print("pos=", p.position, " sp=", ms[12].get_service_point(), " target=", p._target)
		Input.action_press("interact")
	if t == 322:
		Input.action_release("interact")
		print("M13 state=", ms[12].state, " yarn=", ms[12].yarn_left, " box=", ms[12].box_count, " wagen goods=", p.goods, " garn=", p.yarn)
		p.position = Vector2(190, 540)
	if t == 326: Input.action_press("interact")
	if t == 328:
		Input.action_release("interact"); print("geliefert=", main.delivered, " wagen=", p.goods)
		return true
	return false
