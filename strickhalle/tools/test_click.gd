extends SceneTree
## Funktionstest Maussteuerung: Klick auf Maschine mit Störung, Garnlager, Maschine, Warenausgang.
var main: Node
var t := 0
var p
var ms: Array
var step := 0
var wait := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	t += 1
	if t == 2:
		main._on_start()
		p = main.get_node("Objects/Player"); ms = main.machines
		for m in ms:
			m.faults_per_minute = 0.0
			m.fault_index = -1
			m._refresh_state()
		ms[5].start_fault(1)
		ms[12].yarn_left = 0; ms[12].box_count = 20; ms[12]._refresh_state()
		p.click_at(ms[5].global_position + Vector2(0, -40))  # Klick auf den Schrank von M06
	if t == 2 + 600:
		print("M06 nach Klick: state=", ms[5].state, " (0=läuft) pos=", p.position)
		p.click_at(Vector2(100, 500))  # Garnlager
	if t == 2 + 1200:
		print("Garn auf Wagen: ", p.yarn_packs)
		p.click_at(ms[12].get_service_point())  # Box von M13
	if t == 2 + 1800:
		print("M13 state=", ms[12].state, " yarn=", ms[12].yarn_left, " box=", ms[12].box_count, " wagen goods=", p.goods)
		p.click_at(Vector2(1820, 600))  # Warenausgang
	if t == 2 + 2600:
		print("geliefert=", main.delivered, " wagen=", p.goods)
		p.click_at(Vector2(900, 560))  # Boden
	if t == 2 + 2900:
		print("Bodenklick pos=", p.position.round())
		return true
	return false
