@tool
class_name CelestialBody
extends OrbitalBody

@export_range(-1, 13, 1) var art_index: int = -1:
	set(value):
		art_index = clampi(value, -1, 13)
		_update_art()

func _ready() -> void:
	super._ready()
	_update_art()

func _update_art() -> void:
	var art := get_node_or_null("Art") as Sprite2D
	if art == null:
		return
	art.visible = art_index >= 0
	if art.visible:
		art.frame = art_index
