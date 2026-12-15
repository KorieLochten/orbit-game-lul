extends Control

@onready var camera : Camera2D = $MainScene/Camera
var level_instance


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func load_level(level_id : int):
	#clear the previous persistent nodes
	
	
	
	# Save things that need to persist before unloading
	# Likely just the 'Checkpoint Platform' that is the goal of the level
	
	# checkpoint.reparent(..., true)
	
	# ...
	unload_level()
	var level_path = "res://levels/%s.tscn" %level_id
	print(level_path)
	var level = load(level_path)
	print(level)
	level_instance = level.instantiate()
	print(level_instance)
	add_child(level_instance)
	pass

func unload_level():
	if (is_instance_valid(level_instance)):
		level_instance.queue_free()
	level_instance = null
	pass

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_1_pressed() -> void:
	load_level(1)
	pass # Replace with function body.


func _on_2_pressed() -> void:
	load_level(2)
	pass # Replace with function body.
