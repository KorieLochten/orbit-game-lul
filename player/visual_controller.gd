class_name VisualController extends Node2D

@onready var panel_left: Node2D = %PanelLeft
@onready var panel_right: Node2D = %PanelRight

var sprite_segments: Array[Sprite2D]



func _ready() -> void:
	
	var sprites: Array[Node] = find_children("*", "Sprite2D")
	sprite_segments.assign(sprites)
	
	pass


func close_flaps():
	var tween: Tween = create_tween()
	tween.tween_property(panel_right, "rotation", deg_to_rad(103), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	tween.parallel().tween_property(panel_left, "rotation", deg_to_rad(-74), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	pass

func open_flaps():
	var tween: Tween = create_tween()
	tween.tween_property(panel_right, "rotation", 0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	tween.parallel().tween_property(panel_left, "rotation", 0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	pass


func _on_flight_state_updated(state: FlightController.FlightState):
	match state:
		FlightController.FlightState.ORBITING:
			open_flaps()
		FlightController.FlightState.DRIFTING:
			open_flaps()
		FlightController.FlightState.CHARGING:
			close_flaps()
	
	pass
