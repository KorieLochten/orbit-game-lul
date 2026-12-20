class_name OrbitLevel
extends Node2D

@export var next_level_scene: PackedScene

@export var offset_from_previous_end: Vector2 = Vector2.ZERO

@export var last_level: bool = false

var _player_spawner: PlayerSpawner

func _ready() -> void:
	_player_spawner = get_player_spawner()
	
func setup(player: Player):
	if _player_spawner:
		_player_spawner.spawn(player);

func get_player_spawner() -> PlayerSpawner:
	for child in get_children():
		if child is PlayerSpawner:
			return child
		
	return null;

func place_after(previous_end_position: Vector2) -> void:
	global_position = previous_end_position + offset_from_previous_end

func get_gravity_wells() -> Array[GravityWell]:
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well) and not well.is_queued_for_deletion() and is_ancestor_of(well):
			wells.append(well)
	return wells
