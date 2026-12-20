class_name CameraController
extends Node

@onready var camera : Camera2D = Camera2D.new()

@export var position_response: float = 5.0
@export var zoom_response: float = 4.0
@export var travel_zoom: float = 0.5
@export var orbit_padding: float = 100.0
@export var max_orbit_zoom: float = 1.0

@export_group("Shake")
@export var charging_shake_intensity: float = 8.0
@export var shake_fade_speed: float = 60.0

var _player: Player
var _follow_player: bool = false
var _current_well: GravityWell
var _tracked_well: GravityWell
var _was_following_player: bool = false
var _has_camera_target: bool = false
var _position_offset: Vector2 = Vector2.ZERO
var _target_position: Vector2 = Vector2.ZERO
var _target_zoom: float = 0.5
var _is_charging: bool = false
var _charging_shake_strength: float = 0.0
var _impulse_shake_strength: float = 0.0
var _shake_rng := RandomNumberGenerator.new()

var _mouse_down: bool = false

func _process(delta: float) -> void:
	_update_shake(delta)
	if _player == null:
		return

	if _follow_player:
		_target_position = _player.global_position
		_target_zoom = travel_zoom
	else:
		if not is_instance_valid(_current_well):
			return
		focus_on_rect(
			_current_well.orbit_path.get_world_bounds(_player.orbit_path_offset),
			orbit_padding
		)

	var position_step := clampf(position_response * delta, 0.0, 1.0)
	var zoom_step := clampf(zoom_response * delta, 0.0, 1.0)

	if not _has_camera_target:
		_has_camera_target = true
		_was_following_player = _follow_player
		_tracked_well = _current_well
	elif _follow_player != _was_following_player or (not _follow_player and _current_well != _tracked_well):
		_position_offset = camera.global_position - _target_position
		_was_following_player = _follow_player
		_tracked_well = _current_well

	_position_offset = _position_offset.lerp(Vector2.ZERO, position_step)
	camera.global_position = _target_position + _position_offset
	var z := lerpf(camera.zoom.x, _target_zoom, zoom_step)
	camera.zoom = Vector2(z, z)

func setup(player: Player) -> void:
	_player = player

func focus_on_rect(bounds: Rect2, padding: float) -> void:
	var padded: Rect2 = bounds.grow(maxf(padding, 0.0))
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var zoom_x: float = screen.x / maxf(padded.size.x, 1.0)
	var zoom_y: float = screen.y / maxf(padded.size.y, 1.0)
	_target_position = padded.get_center()
	_target_zoom = minf(minf(zoom_x, zoom_y), max_orbit_zoom)

func _ready() -> void:
	add_child(camera)
	camera.make_current()
	camera.zoom = Vector2(0.5, 0.5)

func on_flight_state_updated(state: FlightController.FlightState) -> void:
	_is_charging = state == FlightController.FlightState.CHARGING
	match state:
		FlightController.FlightState.ORBITING, FlightController.FlightState.CHARGING:
			_follow_player = false
		FlightController.FlightState.LIFT_OFF, FlightController.FlightState.FREE_FLIGHT, FlightController.FlightState.SETTLING:
			_follow_player = true

func on_orbit_changed(_previous_well: GravityWell, well: GravityWell) -> void:
	_current_well = well

func _update_shake(delta: float) -> void:
	var step: float = maxf(shake_fade_speed, 1.0) * delta
	var charging_target: float = maxf(charging_shake_intensity, 0.0) if _is_charging else 0.0
	_charging_shake_strength = move_toward(_charging_shake_strength, charging_target, step)
	_impulse_shake_strength = maxf(_impulse_shake_strength - step, 0.0)
	var strength: float = maxf(_charging_shake_strength, _impulse_shake_strength)
	if strength <= 0.0:
		camera.offset = Vector2.ZERO
		return

	var direction := Vector2.from_angle(_shake_rng.randf_range(0.0, TAU))
	var displacement_pixels := direction * (_shake_rng.randf() * strength)
	camera.offset = displacement_pixels / maxf(camera.zoom.x, 0.001)

func shake(intensity: float) -> void:
	_impulse_shake_strength = maxf(_impulse_shake_strength, maxf(intensity, 0.0))
	
