class_name OrbitLevel
extends Node2D

@onready var _player_spawn: Marker2D = $PlayerSpawn

func get_spawn_transform() -> Transform2D:
	return _player_spawn.global_transform


func get_gravity_wells() -> Array[GravityWell]:
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well) and not well.is_queued_for_deletion() and is_ancestor_of(well):
			wells.append(well)
	return wells
