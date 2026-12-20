class_name PlayerSpawner
extends Marker2D

@export var initial_velocity: Vector2 = Vector2(150, 0)

func spawn(player: Player) -> void:
	player.initial_velocity = initial_velocity
	player.reset_for_level(global_transform)
