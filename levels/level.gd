class_name OrbitLevel
extends Node2D


@export var _player_spawn: PlayerSpawner


func get_player_spawn() -> PlayerSpawner:
	return _player_spawn

func get_spawn_transform() -> Transform2D:
	if not _player_spawn:
		return Transform2D(0.0, Vector2.ZERO)

	return _player_spawn.global_transform
