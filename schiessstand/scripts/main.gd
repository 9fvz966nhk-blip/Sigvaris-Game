extends Node2D
## Hauptszene: baut die Welt auf und verbindet die Teile über Signale.

@export var player_start: Vector2 = Vector2(480, 380)
@export var barrel_scene: PackedScene = preload("res://scenes/barrel.tscn")
@export var explosion_scene: PackedScene = preload("res://scenes/explosion.tscn")
## Flaschen näher als dieser Anteil von R gehen mit hoch.
@export var chain_factor: float = 0.85
## Verzögerung der Kettenreaktion: Grundwert + Abstand / Tempo.
@export var chain_base_delay: float = 0.06
@export var chain_speed: float = 900.0
## Wie schnell das Wackeln abklingt.
@export var shake_decay: float = 9.0
@export var max_shake: float = 16.0

## Startaufstellung der Flaschen.
const BARREL_LAYOUT: Array[Vector2] = [
	# 6 Stück um (590, 210)
	Vector2(571, 202), Vector2(590, 200), Vector2(609, 202),
	Vector2(580, 218), Vector2(600, 218), Vector2(590, 235),
	# 1 Stück direkt an der Kiste
	Vector2(534, 155),
	# 4 Stück um (370, 300)
	Vector2(360, 290), Vector2(380, 290), Vector2(360, 310), Vector2(380, 310),
]

var _shake: float = 0.0
## Erhöht sich bei jedem Reset, damit alte Ketten-Timer nichts mehr auslösen.
var _generation: int = 0

@onready var player: Player = $Objects/Player
@onready var camera: Camera2D = $Camera2D
@onready var barrels: Node2D = $Objects/Barrels
@onready var explosions: Node2D = $Explosions
@onready var crate: Crate = $Objects/Crate


func _ready() -> void:
	Game.reset_requested.connect(_on_reset_requested)
	Game.explosion_requested.connect(_on_explosion_requested)
	Game.shake_requested.connect(_on_shake_requested)
	Game.barrel_place_requested.connect(place_barrel)
	_on_reset_requested()
	Game.start_round()


func _unhandled_input(event: InputEvent) -> void:
	# Vom Touch emulierte Mausklicks ignorieren, Touch läuft über das HUD.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed("reset"):
		Game.reset_requested.emit()
	elif event.is_action_pressed("place_barrel"):
		place_barrel(get_global_mouse_position())
	elif event.is_action_pressed("shoot"):
		if Game.place_mode:
			place_barrel(get_global_mouse_position())
		else:
			player.trigger_held = true
	elif event.is_action_released("shoot"):
		player.trigger_held = false


func _process(delta: float) -> void:
	if _shake > 0.05:
		camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
		_shake *= exp(-shake_decay * delta)
	else:
		_shake = 0.0
		camera.offset = Vector2.ZERO


func _on_reset_requested() -> void:
	_generation += 1
	_shake = 0.0
	player.global_position = player_start
	player.velocity = Vector2.ZERO
	player.trigger_held = false
	Game.place_mode = false
	for child: Node in barrels.get_children():
		child.queue_free()
	for child: Node in explosions.get_children():
		child.queue_free()
	for p: Vector2 in BARREL_LAYOUT:
		spawn_barrel(p)


## Flasche vom Spieler setzen lassen, wenn dort Platz ist.
func place_barrel(pos: Vector2) -> void:
	if pos.y > 430.0 or pos.x < 8.0 or pos.x > Game.FIELD_SIZE.x - 8.0 or pos.y < 8.0:
		return
	for node: Node in get_tree().get_nodes_in_group("barrels"):
		if (node as Node2D).global_position.distance_to(pos) < 18.0:
			return
	if crate.cell_at(crate.to_local(pos)) >= 0:
		return
	spawn_barrel(pos)


func spawn_barrel(pos: Vector2) -> void:
	var b: Barrel = barrel_scene.instantiate()
	b.position = pos
	barrels.add_child(b)


func _on_shake_requested(amount: float) -> void:
	_shake = minf(_shake + amount, max_shake)


func _on_explosion_requested(pos: Vector2) -> void:
	var e: Node2D = explosion_scene.instantiate()
	e.position = pos - Vector2(0.0, 9.0)  # Mitte der Flasche, nicht der Boden
	explosions.add_child(e)
	var radius: float = Game.explosion_radius
	Game.explosion_happened.emit(pos, radius)

	# Kettenreaktion: erst sammeln, dann nach dem Durchlauf auslösen.
	var queue: Array[Dictionary] = []
	for node: Node in get_tree().get_nodes_in_group("barrels"):
		var b: Barrel = node as Barrel
		if b == null or b.exploded or b.pending:
			continue
		var d: float = b.global_position.distance_to(pos)
		if d < chain_factor * radius:
			queue.append({"barrel": b, "delay": chain_base_delay + d / chain_speed})
	for item: Dictionary in queue:
		var b: Barrel = item.barrel
		b.pending = true
		_trigger_later(b, item.delay)


func _trigger_later(b: Barrel, delay: float) -> void:
	var gen: int = _generation
	await get_tree().create_timer(delay, false).timeout
	if gen == _generation and is_instance_valid(b):
		b.explode()
