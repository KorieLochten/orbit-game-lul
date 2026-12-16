class_name PlayerSpawner
extends Marker2D

func spawn(player: Player) -> void:
	player.reset_for_level(global_transform)
