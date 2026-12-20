class_name PlayerSpawner
extends Marker2D

@export var initial_velocity: Vector2 = Vector2(150, 0)

func spawn(player: Player) -> void:
	player.initial_velocity = initial_velocity
	var well = player.init_well
	if well:
		var well_position = well.global_position + Vector2.RIGHT * well.orbit_path.get_bounding_radius()
		var well_transform : Transform2D = well.global_transform
		well_transform.origin = well_position
		player.reset_for_level(well_transform)
	else:
		player.reset_for_level(global_transform)
	
