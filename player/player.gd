@tool
class_name Player
extends OrbitalBody

@onready var flight_controller: FlightController = $FlightController
@onready var visual_controller: VisualController = $VisualController
#@onready var _camera: Camera2D = $Camera2D

#TODO Panel Collision
#TODO Destruct
#TODO orbital controller directional weight offset

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	flight_controller.setup(self, orbit_controller)
	flight_controller.flight_state_updated.connect(visual_controller._on_flight_state_updated)
	visual_controller._on_flight_state_updated(flight_controller.flight_state)


func reset_for_level(spawn_transform: Transform2D) -> void:
	super.reset_for_level(spawn_transform)
	flight_controller.reset()
	#_camera.reset_smoothing()

func _update_orbit(wells: Array[GravityWell], delta: float) -> void:
	flight_controller.update_flight(wells, Input.is_action_pressed("thrust"), delta)


func _uses_exclusive_orbit() -> bool:
	return flight_controller.is_following_orbit()

func _should_align_to_orbit() -> bool:
	return flight_controller.is_following_orbit()


func _record_orbit_travel(distance: float) -> void:
	flight_controller.record_orbit_travel(distance)
