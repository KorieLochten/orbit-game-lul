class_name VisualController
extends Node2D

@onready var panel_left: Node2D = %PanelLeft
@onready var panel_right: Node2D = %PanelRight
@onready var particles: CPUParticles2D = %Smoke
@onready var particles2: CPUParticles2D = %Fire
@export var dish: Sprite2D 
var sprite_segments: Array[Sprite2D]
var _flap_tween: Tween
var total_time: float

func _ready() -> void:
	sprite_segments.assign(find_children("*", "Sprite2D"))


func close_flaps() -> void:
	_tween_flaps(deg_to_rad(-74.0), deg_to_rad(103.0))

#func _process(delta: float) -> void:
#	total_time += delta
#	dish.rotation_degrees = sin(total_time * 20) * 45 - 45
	
func open_flaps() -> void:
	_tween_flaps(0.0, 0.0)

func thrust_on() -> void:
	particles.emitting = true
	particles2.emitting = true
func thrust_off() -> void:
	particles.emitting = false
	particles2.emitting = false 

func _tween_flaps(left_angle: float, right_angle: float) -> void:
	if is_instance_valid(_flap_tween):
		_flap_tween.kill()
	_flap_tween = create_tween().set_parallel(true)
	_flap_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	_flap_tween.tween_property(panel_left, "rotation", left_angle, 1.0)
	_flap_tween.tween_property(panel_right, "rotation", right_angle, 1.0)


func _on_flight_state_updated(state: FlightController.FlightState) -> void:
	if state == FlightController.FlightState.CHARGING:
		close_flaps()
		thrust_on()
	else:
		open_flaps()
		thrust_off()
