extends SceneTree
## Leistungstest: misst Bildrate und Skriptzeit pro Bild über 6 s.
var main: Node
var frame := 0
var t0 := 0
var proc := 0.0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main._on_start()
	if frame == 60:
		t0 = Time.get_ticks_msec()
	if frame > 60:
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
	if frame == 360:
		var secs: float = (Time.get_ticks_msec() - t0) / 1000.0
		print("FPS=", snappedf(300.0 / secs, 0.1), " Skriptzeit/Bild=", snappedf(proc / 300.0 * 1000.0, 0.01), " ms  Draw-Calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " Objekte=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		return true
	return false
