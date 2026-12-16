@tool
extends Node2D




@export var planet_sprite: Sprite2D
@export var color_ramp: GradientTexture1D:
	set(new_value):
		color_ramp = new_value
		update_mat()

@export_range(0.01, 0.5, 0.01) var planet_radius: float = 0.5:
	set(new_value):
		planet_radius = new_value
		update_mat()

		pass


func _ready() -> void:
	if Engine.is_editor_hint():
		update_mat()
	pass

func update_mat():
	if not planet_sprite:
		return
	
	if not planet_sprite.material:
		return
	
	planet_sprite.material = planet_sprite.material.duplicate()
	
	
	planet_sprite.material.set_shader_parameter("planet_size", planet_radius)
	
	if not color_ramp:
		color_ramp = GradientTexture1D.new()
	
	planet_sprite.material.set_shader_parameter("color_ramp", color_ramp)
	pass
