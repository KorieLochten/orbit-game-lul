class_name OrbitWorld
extends Node2D

@onready var _player: Player = $Player
@onready var _level: Node2D = $Level

func _ready() -> void:
	_setup_orbital_bodies()
	var spawners: Array[PlayerSpawner] = _get_player_spawners(_level)
	assert(spawners.size() == 1, "A level needs exactly one PlayerSpawner.")
	spawners[0].spawn(_player)

func get_player() -> Player:
	return _player


func get_current_level() -> Node2D:
	return _level


func get_gravity_wells() -> Array[GravityWell]:
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well) and not well.is_queued_for_deletion() and _level.is_ancestor_of(well):
			wells.append(well)
	return wells


func load_level(scene: PackedScene) -> bool:
	if scene == null or not scene.can_instantiate():
		return false
	var instance: Node = scene.instantiate()
	var next_level := instance as Node2D
	if next_level == null or next_level is OrbitWorld:
		instance.free()
		return false
	var spawners: Array[PlayerSpawner] = _get_player_spawners(next_level)
	if spawners.size() != 1:
		next_level.free()
		return false

	remove_child(_level)
	_level.queue_free()
	_level = next_level
	_level.name = "Level"
	add_child(_level)
	_setup_orbital_bodies()
	spawners[0].spawn(_player)
	return true

func _get_player_spawners(level: Node2D) -> Array[PlayerSpawner]:
	var spawners: Array[PlayerSpawner] = []
	for node in level.find_children("*", "", true, false):
		if node is PlayerSpawner:
			spawners.append(node)
	return spawners
	
func _setup_orbital_bodies() -> void:
	for node in get_tree().get_nodes_in_group("orbital_bodies"):
		var body := node as OrbitalBody
		
		if body == null or body.is_queued_for_deletion():
			continue
			
		if body == _player or _level.is_ancestor_of(body):
			body.setup(self)
