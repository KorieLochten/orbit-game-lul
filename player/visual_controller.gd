class_name VisualController
extends Node2D

@onready var panel_left: Node2D = %PanelLeft
@onready var panel_right: Node2D = %PanelRight
@onready var smoke_particles: CPUParticles2D = $Smoke
@onready var fire_particles: CPUParticles2D = $Fire
@export var dish: Sprite2D
var sprite_segments: Array[Sprite2D]
var _flap_tween: Tween

@export var fire_gradient_initial: Array[Color] = [Color(1.398, 0.778, 0.0), Color("fffb1a"), Color(1.237, 1.398, 0.0), Color(1.224, 1.375, 0.006), Color("ff0000")]
@export var fire_gradient_end: Array[Color] = [Color(0.358, 0.0, 1.375), Color("0033ff"), Color(0.295, 0.0, 1.391), Color(0.0, 1.398, 1.26), Color(0.036, 0.0, 1.398)]

var _body: OrbitalBody
var _flight_controller: FlightController
#TODO something
var current_charged_start: float

@export var duration = 2.0
var elapsed_time = 0.0

func setup(body: OrbitalBody, flight_controller: FlightController):
	_body = body
	_flight_controller = flight_controller

func _ready() -> void:
	sprite_segments.assign(find_children("*", "Sprite2D"))

func close_flaps() -> void:
	_tween_flaps(deg_to_rad(-40), deg_to_rad(70.0))
func open_flaps() -> void:
	_tween_flaps(0.0, 0.0)

func thrust_on() -> void:
	smoke_particles.emitting = true
	fire_particles.emitting = true
	elapsed_time = 0.0
	fire_particles.color_ramp.colors = fire_gradient_initial
	
func thrust_off() -> void:
	smoke_particles.emitting = false
	fire_particles.emitting = false 


func _tween_flaps(left_angle: float, right_angle: float) -> void:
	if is_instance_valid(_flap_tween):
		_flap_tween.kill()
	_flap_tween = create_tween().set_parallel(true)
	_flap_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	_flap_tween.tween_property(panel_left, "rotation", left_angle, 1.0)
	_flap_tween.tween_property(panel_right, "rotation", right_angle, 1.0)

func _process(delta: float) -> void:
	if not fire_particles.emitting:
		return
	
	var new_ramp = []
	var alpha = clampf(elapsed_time / duration, 0.0, 1.0)
	
	for index in fire_gradient_initial.size():
		var old_ramp_color = fire_gradient_initial[index]
		var new_ramp_color = fire_gradient_end[index]
		new_ramp.append(
			old_ramp_color.lerp(new_ramp_color, alpha)
		)
		
	
	fire_particles.color_ramp.colors = new_ramp
	
	elapsed_time += delta
	
func _on_flight_state_updated(state: FlightController.FlightState) -> void:
	if state == FlightController.FlightState.CHARGING:
		close_flaps()
		thrust_on()
	else:
		open_flaps()
		thrust_off()
