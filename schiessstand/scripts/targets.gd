class_name Targets
extends Node2D
## Lässt Pappkameraden an freien Stellen auftauchen, solange die Runde läuft.

@export var target_scene: PackedScene = preload("res://scenes/target.tscn")
@export var max_targets: int = 4
@export var spawn_interval_min: float = 0.8
@export var spawn_interval_max: float = 1.8
## Bereich, in dem Ziele auftauchen dürfen.
@export var spawn_area: Rect2 = Rect2(60, 70, 840, 330)
## Mindestabstand zu Flaschen, Kiste, Spieler und anderen Zielen.
@export var min_distance: float = 40.0

var _timer: float = 0.5


func _ready() -> void:
	Game.reset_requested.connect(_clear)


func _clear() -> void:
	for child: Node in get_children():
		child.queue_free()
	_timer = 0.5


func _process(delta: float) -> void:
	if not Game.round_active:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(spawn_interval_min, spawn_interval_max)
	if get_child_count() >= max_targets:
		return
	var pos: Vector2 = Vector2.ZERO
	for attempt: int in 20:
		var p: Vector2 = Vector2(
			randf_range(spawn_area.position.x, spawn_area.end.x),
			randf_range(spawn_area.position.y, spawn_area.end.y))
		if _is_free(p):
			pos = p
			break
	if pos == Vector2.ZERO:
		return
	var t: Node2D = target_scene.instantiate()
	t.position = pos
	add_child(t)


func _is_free(p: Vector2) -> bool:
	for group: String in ["barrels", "targets", "player_group"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if (node as Node2D).global_position.distance_to(p) < min_distance:
				return false
	for node: Node in get_tree().get_nodes_in_group("ray_targets"):
		if node is Crate:
			var crate: Crate = node
			if Rect2(crate.global_position - Vector2(60, 70), Vector2(120, 130)).has_point(p):
				return false
	return true
