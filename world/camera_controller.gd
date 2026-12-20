class_name CameraController
extends Node

@onready var camera : Camera2D = Camera2D.new()

@export var position_response: float = 5.0
@export var zoom_response: float = 4.0
@export var travel_zoom: float = 0.5
@export var orbit_padding: float = 100.0
@export var max_orbit_zoom: float = 1.0
@export_range(0.1, 1.0, 0.05) var min_charging_preview_zoom: float = 0.2
@export_range(0.05, 1.0, 0.05) var preview_update_interval: float = 0.2

@export_group("Shake")
@export var charging_shake_intensity: float = 8.0
@export var shake_fade_speed: float = 60.0

var _player: Player
var _world: OrbitWorld
var _follow_player: bool = false
var _current_well: GravityWell
var _preview_wells: Array[GravityWell] = []
var _preview_time: float = 0.0
var _has_camera_target: bool = false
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
		if not is_instance_valid(_current_well) or not _current_well.has_orbit_path(_player.orbit_path_offset):
			return
		var bounds: Rect2 = _current_well.get_focus_bounds(_player.orbit_path_offset)
		if _is_charging:
			_preview_time += delta
			if _preview_time >= preview_update_interval:
				_preview_time = 0.0
				_update_preview_wells()
			for well in _preview_wells:
				if not is_instance_valid(well):
					continue
				var merged: Rect2 = bounds.merge(well.get_focus_bounds(_player.orbit_path_offset))
				if _zoom_to_fit(merged, orbit_padding) >= min_charging_preview_zoom:
					bounds = merged
		focus_on_rect(bounds, orbit_padding)

	var position_step := clampf(position_response * delta, 0.0, 1.0)
	var zoom_step := clampf(zoom_response * delta, 0.0, 1.0)

	if not _has_camera_target:
		_has_camera_target = true
		camera.global_position = _target_position
	else:
		camera.global_position = camera.global_position.lerp(_target_position, position_step)
	var z := lerpf(camera.zoom.x, _target_zoom, zoom_step)
	camera.zoom = Vector2(z, z)

func setup(player: Player, world: OrbitWorld) -> void:
	_player = player
	_world = world

func _update_preview_wells() -> void:
	var previous_preview: Array[GravityWell] = _preview_wells.duplicate()
	_preview_wells.clear()
	if not is_instance_valid(_world) or not is_instance_valid(_current_well):
		return
	var nearby: Array[GravityWell] = _world.get_nearby_wells(_player, _current_well, _world.nearby_well_range * 1.15)
	for well in nearby:
		var distance: float = _current_well.global_position.distance_to(well.global_position)
		var limit: float = _world.nearby_well_range * (1.15 if previous_preview.has(well) else 1.0)
		if distance > limit:
			continue
		_preview_wells.append(well)
	_preview_wells.sort_custom(func(a: GravityWell, b: GravityWell) -> bool:
		return _current_well.global_position.distance_squared_to(a.global_position) < _current_well.global_position.distance_squared_to(b.global_position)
	)

func focus_on_rect(bounds: Rect2, padding: float) -> void:
	var padded: Rect2 = bounds.grow(maxf(padding, 0.0))
	_target_position = padded.get_center()
	_target_zoom = _zoom_to_fit(bounds, padding)

func _zoom_to_fit(bounds: Rect2, padding: float) -> float:
	var padded: Rect2 = bounds.grow(maxf(padding, 0.0))
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var zoom_x: float = screen.x / maxf(padded.size.x, 1.0)
	var zoom_y: float = screen.y / maxf(padded.size.y, 1.0)
	return minf(minf(zoom_x, zoom_y), max_orbit_zoom)

func _ready() -> void:
	add_child(camera)
	camera.make_current()
	camera.zoom = Vector2(0.5, 0.5)

func on_flight_state_updated(state: FlightController.FlightState) -> void:
	_is_charging = state == FlightController.FlightState.CHARGING
	_preview_wells.clear()
	_preview_time = preview_update_interval
	match state:
		FlightController.FlightState.ORBITING, FlightController.FlightState.CHARGING:
			_follow_player = false
		FlightController.FlightState.LIFT_OFF, FlightController.FlightState.FREE_FLIGHT, FlightController.FlightState.SETTLING:
			_follow_player = true

func on_orbit_changed(_previous_well: GravityWell, well: GravityWell) -> void:
	_current_well = well
	_preview_wells.clear()
	_preview_time = preview_update_interval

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
	
