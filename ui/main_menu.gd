extends Control


var world: PackedScene = preload("res://world/world.tscn")
@export var game: PackedScene
@export var debug_skip: bool = false

func _on_play_button_pressed() -> void:
	if debug_skip:
		get_tree().change_scene_to_packed(world)
	else:
		get_tree().change_scene_to_packed(game)
