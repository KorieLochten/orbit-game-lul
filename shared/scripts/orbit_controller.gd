class_name OrbitController
extends Node

@export_group("Orbit movement")

@export_range(0.0, 1.0) var orbit_guidance: float = 1.0

@export var orbit_velocity_response: float = 2.8:
	set(value):
		if value > 0.0:
			orbit_velocity_response = value

@export var orbit_lookahead_time: float = 0.2:
	set(value):
		if value > 0.0:
			orbit_lookahead_time = value

@export var max_orbit_acceleration: float = 1200.0:
	set(value):
		if value > 0.0:
			max_orbit_acceleration = value

@export_group("Settling")

@export var settle_path_tolerance: float = 24.0

@export_range(1.0, 89.0, 1.0) var settle_max_drift_angle: float = 45.0

@export var settle_min_orbit_speed: float = 12.0

@export var settle_duration: float = 0.3

signal orbit_changed(previous_well: GravityWell, well: GravityWell)

var active_well: GravityWell:
	get:
		return _active_well if is_instance_valid(_active_well) else null
var orbit_well: GravityWell:
	get:
		return _orbit_well if is_instance_valid(_orbit_well) else null
var orbit_distance: float:
	get:
		return _orbit_distance
var target_speed: float = 0.0

var _body: OrbitalBody
var _active_well: GravityWell
var _active_well_id: int = 0
var _orbit_well: GravityWell
var _settled_time: float = 0.0
var _orbit_distance: float = 0.0
var _orbit_path_revision: int = 0
var _last_path_position := Vector2.ZERO


func setup(body: OrbitalBody) -> void:
	_body = body
	reset()

func reset() -> void:
	set_well(null)
	_settled_time = 0.0
	_orbit_distance = 0.0
	_orbit_path_revision = 0
	target_speed = 0.0

func set_well(well: GravityWell) -> void:
	if not _is_usable_well(well):
		well = null
	var next_id: int = well.get_instance_id() if well != null else 0
	if next_id == _active_well_id:
		return
	var previous_orbit: GravityWell = orbit_well
	_active_well = well
	_active_well_id = next_id
	_orbit_well = null
	_settled_time = 0.0
	_orbit_distance = 0.0
	_orbit_path_revision = 0
	target_speed = well.base_orbit_speed if well != null else 0.0
	sync_path_progress()
	if previous_orbit != null:
		orbit_changed.emit(previous_orbit, null)

func update_orbit_state(delta: float) -> void:
	var well: GravityWell = active_well
	if not _is_usable_well(well):
		set_well(null)
		return
	if orbit_well == well:
		return
	var following_orbit: bool = _is_following_path(well)
	if following_orbit:
		_settled_time += delta
	else:
		_settled_time = maxf(_settled_time - delta, 0.0)
	if following_orbit and _settled_time >= settle_duration:
		sync_path_progress()
		_orbit_well = well
		orbit_changed.emit(null, well)

func calculate_guidance(body_velocity: Vector2, source_velocity: Vector2 = Vector2.ZERO) -> Vector2:
	if not _is_usable_well(active_well):
		return Vector2.ZERO
	return _orbit_acceleration(active_well, body_velocity, source_velocity)

func _orbit_acceleration(well: GravityWell, body_velocity: Vector2, source_velocity: Vector2) -> Vector2:
	if _orbit_path_revision != well.get_orbit_revision(_body.orbit_path_offset):
		sync_path_progress()
	var lookahead: float = minf(well.base_orbit_speed * orbit_lookahead_time, well.get_orbit_length(_body.orbit_path_offset) * 0.25)
	var target_point: Vector2 = well.get_orbit_point(_orbit_distance + lookahead * _body.current_direction, _body.orbit_path_offset)
	var speed: float = target_speed if target_speed > 0.0 else well.base_orbit_speed
	var desired_velocity: Vector2 = source_velocity + _body.global_position.direction_to(target_point) * speed
	var speed_multiplier: float = maxf(speed / well.base_orbit_speed, 1.0)
	var response: float = orbit_velocity_response * speed_multiplier
	var acceleration_limit: float = max_orbit_acceleration * speed_multiplier * speed_multiplier
	return ((desired_velocity - body_velocity) * response).limit_length(acceleration_limit)

func sync_path_progress() -> void:
	if not _is_usable_well(active_well):
		_orbit_distance = 0.0
		_orbit_path_revision = 0
		return
	_orbit_distance = active_well.get_nearest_orbit_distance(_body.global_position, _body.orbit_path_offset)
	_orbit_path_revision = active_well.get_orbit_revision(_body.orbit_path_offset)
	_last_path_position = active_well.orbit_path.to_local(_body.global_position)

func record_movement(body_dir: float) -> float:
	if not _is_usable_well(active_well):
		return 0.0
	if _orbit_path_revision != active_well.get_orbit_revision(_body.orbit_path_offset):
		sync_path_progress()
		return 0.0
	var local_position: Vector2 = active_well.orbit_path.to_local(_body.global_position)
	var distance_scale: float = active_well.orbit_path.get_world_distance_scale()
	var movement: float = local_position.distance_to(_last_path_position) * distance_scale
	_last_path_position = local_position
	var bake_interval: float = active_well.orbit_path.curve.bake_interval * distance_scale
	var window: float = maxf(movement * 2.0 + bake_interval, bake_interval * 2.0)
	var nearest: float = active_well.orbit_path.nearest_distance_near(_body.global_position, _orbit_distance, window, _body.orbit_path_offset)
	var travelled: float = nearest - _orbit_distance
	_orbit_distance = nearest
	return travelled * body_dir

func get_facing_direction() -> Vector2:
	var well: GravityWell = active_well
	if not _is_usable_well(well):
		return Vector2.ZERO
	return Vector2.from_angle(_sample_facing_angle(well, _orbit_distance))

func get_facing_spin() -> float:
	var well: GravityWell = active_well
	if not _is_usable_well(well):
		return 0.0
	var path: OrbitPath = well.orbit_path
	var relative_velocity: Vector2 = _body.velocity - well.get_source_velocity()
	
	var along_speed: float = relative_velocity.dot(well.get_orbit_forward(_orbit_distance, _body.orbit_path_offset))
	var sample_distance: float = minf(maxf(path.curve.bake_interval * path.get_world_distance_scale(), 0.001), well.get_orbit_length(_body.orbit_path_offset) * 0.125)
	var before: float = _sample_facing_angle(well, _orbit_distance - sample_distance)
	var after: float = _sample_facing_angle(well, _orbit_distance + sample_distance)
	return (after - before) / (2.0 * sample_distance) * along_speed

func get_speed_multiplier() -> float:
	var well: GravityWell = active_well
	if not _is_usable_well(well):
		return 1.0
	return maxf((_body.velocity - well.get_source_velocity()).length() / well.base_orbit_speed, 1.0)

func _sample_facing_angle(well: GravityWell, distance: float) -> float:
	return well.get_smoothed_orbit_normal_angle(distance, well.base_orbit_speed * orbit_lookahead_time, _body.orbit_path_offset) + float(_body.current_direction) * PI / 2.0

func _is_following_path(well: GravityWell) -> bool:
	var distance: float = well.get_nearest_orbit_distance(_body.global_position, _body.orbit_path_offset)
	var point: Vector2 = well.get_orbit_point(distance, _body.orbit_path_offset)
	var tangent: Vector2 = well.get_orbit_forward(distance, _body.orbit_path_offset) * _body.current_direction
	var relative_velocity: Vector2 = _body.velocity - well.get_source_velocity()
	var alignment: float = relative_velocity.normalized().dot(tangent)
	return (
		_body.global_position.distance_to(point) < settle_path_tolerance
		and alignment >= cos(deg_to_rad(settle_max_drift_angle))
		and relative_velocity.dot(tangent) > settle_min_orbit_speed
	)

func _is_usable_well(well: GravityWell) -> bool:
	return is_instance_valid(_body) and _body.well_controller.can_affect_body(well) and well.has_orbit_path(_body.orbit_path_offset)
