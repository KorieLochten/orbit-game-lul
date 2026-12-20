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

@export_group("Well transfers")

@export var switch_ratio: float = 1.3

@export var switch_delay: float = 0.2

signal well_changed(previous_well: GravityWell, well: GravityWell)

var active_well: GravityWell:
	get:
		return _active_well if is_instance_valid(_active_well) else null
var orbit_distance: float:
	get:
		return _orbit_distance
var target_speed: float = 0.0

var _body: OrbitalBody
var _active_well: GravityWell
var _active_well_id: int = 0
var _challenger: GravityWell
var _challenge_time: float = 0.0
var _orbit_distance: float = 0.0
var _orbit_path_revision: int = 0
var _last_path_position := Vector2.ZERO


func setup(body: OrbitalBody) -> void:
	_body = body
	reset()


func reset() -> void:
	set_well(null)
	_challenger = null
	_challenge_time = 0.0
	_orbit_distance = 0.0
	_orbit_path_revision = 0
	target_speed = 0.0


func set_well(well: GravityWell) -> void:
	if not _is_usable_well(well):
		well = null
	var next_id: int = well.get_instance_id() if well != null else 0
	if next_id == _active_well_id:
		return
	var previous_well: GravityWell = active_well
	_active_well = well
	_active_well_id = next_id
	_challenger = null
	_challenge_time = 0.0
	_orbit_distance = 0.0
	_orbit_path_revision = 0
	target_speed = well.base_orbit_speed if well != null else 0.0
	sync_path_progress()
	well_changed.emit(previous_well, well)


func update_well_selection(wells: Array[GravityWell], delta: float, excluded_well: GravityWell = null, hold_current: bool = false) -> void:
	if not is_instance_valid(_body):
		set_well(null)
		return
	var well: GravityWell = active_well
	if not _is_usable_well(well) or not wells.has(well) or well == excluded_well:
		set_well(null)
	elif hold_current and well.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset) >= 0.002:
		return
	elif well.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset) < 0.002:
		set_well(null)

	var best: GravityWell
	var best_score: float = 0.004
	for candidate in wells:
		if not _is_usable_well(candidate) or candidate == excluded_well:
			continue
		var score: float = candidate.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset)
		if score > best_score:
			best = candidate
			best_score = score
	if active_well == null:
		set_well(best)
		return
	if best == null or best == active_well:
		_challenger = null
		_challenge_time = 0.0
		return
	if best_score <= active_well.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset) * switch_ratio:
		_challenger = null
		_challenge_time = 0.0
		return
	if best != _challenger:
		_challenger = best
		_challenge_time = 0.0
	_challenge_time += delta
	if _challenge_time >= switch_delay:
		set_well(best)


func calculate_acceleration(wells: Array[GravityWell], body_velocity: Vector2, exclusive_orbit: bool = false, source_velocity: Vector2 = Vector2.ZERO) -> Vector2:
	if not is_instance_valid(_body):
		return Vector2.ZERO
	var well: GravityWell = active_well
	if not _is_usable_well(well):
		well = null
	if exclusive_orbit and well != null:
		return well.pull_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset, _orbit_distance).lerp(_orbit_acceleration(well, body_velocity, source_velocity), orbit_guidance)

	var acceleration := Vector2.ZERO
	var included_source: bool = false
	for candidate in wells:
		if not _can_affect_body(candidate):
			continue
		var tracked_distance: float = _orbit_distance if candidate == well else NAN
		acceleration += candidate.pull_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset, tracked_distance)
		if candidate == well:
			included_source = true
	if well != null:
		var pull: Vector2 = well.pull_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset, _orbit_distance)
		
		if not included_source:
			acceleration += pull
		var blend: float = orbit_guidance * well.orbit_influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset)
		acceleration += (_orbit_acceleration(well, body_velocity, source_velocity) - pull) * blend
	return acceleration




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
	var movement: float = local_position.distance_to(_last_path_position)
	_last_path_position = local_position
	var bake_interval: float = active_well.orbit_path.curve.bake_interval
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
	
	var local_velocity: Vector2 = path.to_local(path.global_position + relative_velocity)
	var local_tangent: Vector2 = path.to_local(path.global_position + well.get_orbit_forward(_orbit_distance, _body.orbit_path_offset)).normalized()
	var along_speed: float = local_velocity.dot(local_tangent)
	var sample_distance: float = minf(maxf(path.curve.bake_interval, 0.001), well.get_orbit_length(_body.orbit_path_offset) * 0.125)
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

func _is_usable_well(well: GravityWell) -> bool:
	return _can_affect_body(well) and well.has_orbit_path(_body.orbit_path_offset)

func _can_affect_body(well: GravityWell) -> bool:
	return (
		is_instance_valid(_body)
		and is_instance_valid(well)
		and not well.is_queued_for_deletion()
		and well != _body
		and not _body.is_ancestor_of(well)
		and (well.affects_mask & _body.gravity_layer) != 0
	)
