extends SceneTree
## Funktionstest Maussteuerung (mit --fixed-fps 60):
## Störung reparieren, Garn im Farbregal unten holen (aussen herum), aufstecken, Ware abholen und
## links abliefern, Techniker-Störung mit Fenster und Techniker, Sprechblase.
var main: Node
var t := 0
var p
var ms: Array
var hud
var mech_start := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _shelf(color: int) -> Node2D:
	for s in main.get_tree().get_nodes_in_group("shelves"):
		if s.color_index == color:
			return s
	return null
func _process(_d: float) -> bool:
	t += 1
	if t == 2:
		main._on_start()
		p = main.get_node("Objects/Player"); ms = main.machines; hud = main.get_node("HUD")
		for m in ms:
			m.faults_per_minute = 0.0
			m.fault_index = -1
			m._refresh_state()
		ms[5].start_fault(1)
		ms[12].yarn_left = 0; ms[12].box_count = 20; ms[12]._refresh_state()
		p.click_at(ms[5].global_position + Vector2(0, -40))
	if t == 2 + 600:
		print("1) M06 nach Klick: state=", ms[5].state, " (0=läuft)")
		var sh = _shelf(ms[12].yarn_index)
		print("   M13 braucht ", ms[12].yarn_name(), " -> Regal x=", sh.position.x)
		p.click_at(sh.global_position + Vector2(0, -40))
	if t == 2 + 1300:
		print("2) Garn auf Wagen: ", p.yarn, " pos=", p.position.round(), " begehbar=", p.is_walkable(p.position))
		p.click_at(ms[12].get_service_point())
	if t == 2 + 2100:
		print("3) M13 state=", ms[12].state, " yarn=", ms[12].yarn_left, " box=", ms[12].box_count, " wagen goods=", p.goods, " garn=", p.yarn)
		p.click_at(Vector2(100, 600))  # Warenabgabe links
	if t == 2 + 2900:
		print("4) geliefert=", main.delivered, " wagen=", p.goods)
		ms[16].start_fault(6)  # Motor defekt (Techniker)
		p.click_at(ms[16].get_service_point())
	if t == 2 + 3500:
		print("5) Fenster offen=", hud.dialog_open(), " state M17=", ms[16].state_text())
		hud.mechanic_call_requested.emit(ms[16])
		hud._dialog.visible = false
		mech_start = t
	if t > 2 + 3500 and mech_start > 0 and ms[16].state == 0:
		print("6) Techniker fertig nach ", snappedf((t - mech_start) / 60.0, 0.1), " s (Störzeit Stricker ", ms[16].FAULTS[6]["time"], " s, Techniker doppelt + Weg)")
		mech_start = -1
		for m in ms: m.run_time = m.total_time * 0.78
		main._bubble_level = 0
	if t == 2 + 5200:
		print("7) Sprechblase: '", p._bubble_text, "' Gesichter=", p._bubble_faces, " Techniker zuhause=", main._mechanic.position.round())
		return true
	return false
