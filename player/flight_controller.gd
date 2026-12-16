class_name FlightController
extends Node
signal flight_state_updated(value: FlightState)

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

@export_group("Charging")

@export var charge_amplifier_per_lap: float = 1.0:
	set(value):
		charge_amplifier_per_lap = maxf(value, 0.0)

@export var max_charge_amplifier: float = 4.0:
	set(value):
		max_charge_amplifier = maxf(value, 1.0)

@export_group("Settling")

@export var settle_path_tolerance: float = 24.0:
	set(value):
		if value > 0.0:
			settle_path_tolerance = value

@export_range(1.0, 89.0, 1.0) var settle_max_drift_angle: float = 45.0:
	set(value):
		if value > 0.0:
			settle_max_drift_angle = clampf(value, 1.0, 89.0)

@export var settle_min_orbit_speed: float = 12.0

@export var settle_duration: float = 0.3

@export_group("Well transfers")
## Well priority between switching
@export var switch_ratio: float = 1.3

@export var switch_delay: float = 0.2

@export_group("Debug")

@export var debug_flight_state: bool = false

enum FlightState {
	DRIFTING, # I just be drifting I don't know, drifting makes it sound very exciting, but it is just vibing
	ORBITING,
	CHARGING,
	SETTLING,
}

var flight_state: FlightState = FlightState.DRIFTING:
	set(new_value):
		flight_state = new_value
		flight_state_updated.emit(flight_state)
	
var active_well: GravityWell
var launched_from: GravityWell
var orbit_distance: float:
	get:
		return _orbit_distance

var _player: CharacterBody2D
var _challenger: GravityWell
var _challenge_time: float = 0.0
var _orbit_distance: float = 0.0
var _orbit_path_revision: int = 0
var _charged_distance: float = 0.0
var _charge_base_orbit_speed: float = 0.0
var _target_orbit_speed: float = 0.0
var _settled_time: float = 0.0
var _debug_state_log_time: float = 0.0


func setup(player: CharacterBody2D) -> void:
	_player = player


func reset() -> void:
	flight_state = FlightState.DRIFTING
	active_well = null
	launched_from = null
	_challenger = null
	_challenge_time = 0.0
	_orbit_distance = 0.0
	_orbit_path_revision = 0
	_charged_distance = 0.0
	_charge_base_orbit_speed = 0.0
	_target_orbit_speed = 0.0
	_settled_time = 0.0
	_debug_state_log_time = 0.0


func update_flight(wells: Array[GravityWell], is_thrusting: bool, delta: float) -> void:
	_select_well(wells, delta)
	_update_state(delta, is_thrusting)
	_log_flight_state(delta)


func is_following_orbit() -> bool:
	return is_instance_valid(active_well) and flight_state in [FlightState.ORBITING, FlightState.CHARGING]


func calculate_acceleration(wells: Array[GravityWell]) -> Vector2:
	if is_instance_valid(active_well) and flight_state in [FlightState.ORBITING, FlightState.CHARGING]:
		return active_well.pull_at(_player.global_position).lerp(_orbit_acceleration(active_well), orbit_guidance)

	var acceleration := Vector2.ZERO
	for well in wells:
		acceleration += well.pull_at(_player.global_position)

	if is_instance_valid(active_well) and active_well.has_orbit_path():
		var blend: float = orbit_guidance * active_well.orbit_influence_at(_player.global_position)
		var orbit_acceleration: Vector2 = _orbit_acceleration(active_well)
		acceleration += (orbit_acceleration - active_well.pull_at(_player.global_position)) * blend
	return acceleration


func _orbit_acceleration(well: GravityWell) -> Vector2:
	var distance: float = well.get_nearest_orbit_distance(_player.global_position)
	var lookahead: float = minf(well.base_orbit_speed * orbit_lookahead_time, well.get_orbit_length() * 0.25)
	var target_point: Vector2 = well.get_orbit_point(distance + lookahead * well.orbit_dir)
	var target_speed: float = _target_orbit_speed if _target_orbit_speed > 0.0 else well.base_orbit_speed
	var desired_velocity: Vector2 = _player.global_position.direction_to(target_point) * target_speed
	var speed_multiplier: float = maxf(target_speed / well.base_orbit_speed, 1.0)
	var response: float = orbit_velocity_response * speed_multiplier
	var acceleration_limit: float = max_orbit_acceleration * speed_multiplier * speed_multiplier
	return ((desired_velocity - _player.velocity) * response).limit_length(acceleration_limit)


func record_movement(previous_position: Vector2) -> void:
	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		return
	if _orbit_path_revision != active_well.get_orbit_revision():
		_sync_orbit_path()
		return
	var length: float = active_well.get_orbit_length()
	var nearest_distance: float = active_well.get_nearest_orbit_distance(_player.global_position)
	var previous_distance: float = fposmod(_orbit_distance, length)
	_orbit_distance += wrapf(nearest_distance - previous_distance, -length * 0.5, length * 0.5)
	if flight_state != FlightState.CHARGING:
		return
	if active_well.get_distance_to_orbit(_player.global_position) > settle_path_tolerance:
		return

	var before_movement: float = active_well.get_nearest_orbit_distance(previous_position)
	var travelled: float = wrapf(nearest_distance - before_movement, -length * 0.5, length * 0.5)
	_charged_distance += travelled * active_well.orbit_dir


func _update_state(delta: float, is_thrusting: bool) -> void:
	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		_set_active_well(null)
		_settled_time = 0.0
		return

	match flight_state:
		FlightState.ORBITING:
			_target_orbit_speed = active_well.base_orbit_speed
			if is_thrusting:
				_begin_charging()
		FlightState.CHARGING:
			_update_charging()
			if not is_thrusting:
				_release_orbit()
		FlightState.SETTLING:
			var following_orbit: bool = _is_orbiting()
			if following_orbit:
				_settled_time += delta
			else:
				_settled_time = maxf(_settled_time - delta, 0.0)
			if following_orbit and _settled_time >= settle_duration:
				_finish_settling()
		FlightState.DRIFTING:
			_settled_time = 0.0
			_change_flight_state(FlightState.SETTLING)


func _change_flight_state(next_state: FlightState) -> void:
	if flight_state == next_state:
		return
	var previous_state: FlightState = flight_state
	flight_state = next_state
	if debug_flight_state:
		var well_name: String = str(active_well.name) if is_instance_valid(active_well) else "none"
		print("Flight: %s -> %s | well=%s" % [FlightState.keys()[previous_state], FlightState.keys()[next_state], well_name])


func _finish_settling() -> void:
	_sync_orbit_path()
	_target_orbit_speed = active_well.base_orbit_speed
	if active_well != launched_from:
		launched_from = null
	_change_flight_state(FlightState.ORBITING)


func _begin_charging() -> void:
	_charged_distance = 0.0
	
	_charge_base_orbit_speed = active_well.base_orbit_speed
	_change_flight_state(FlightState.CHARGING)


func _update_charging() -> void:
	var laps_charged: float = maxf(_charged_distance, 0.0) / active_well.get_orbit_length()
	var charge_amplifier: float = minf(1.0 + charge_amplifier_per_lap * laps_charged, max_charge_amplifier)
	_target_orbit_speed = _charge_base_orbit_speed * charge_amplifier


func _release_orbit() -> void:
	launched_from = active_well
	_set_active_well(null)


func _is_orbiting() -> bool:
	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		return false
	var distance: float = active_well.get_nearest_orbit_distance(_player.global_position)
	var point: Vector2 = active_well.get_orbit_point(distance)
	var tangent: Vector2 = active_well.get_orbit_forward(distance) * active_well.orbit_dir
	var alignment: float = _player.velocity.normalized().dot(tangent)

	return (
		_player.global_position.distance_to(point) < settle_path_tolerance
		and alignment >= cos(deg_to_rad(settle_max_drift_angle))
		and _player.velocity.dot(tangent) > settle_min_orbit_speed
	)


func _sync_orbit_path() -> void:
	_orbit_distance = active_well.get_nearest_orbit_distance(_player.global_position)
	_orbit_path_revision = active_well.get_orbit_revision()


func _select_well(wells: Array[GravityWell], delta: float) -> void:
	if not is_instance_valid(active_well) or not wells.has(active_well) or not active_well.has_orbit_path():
		_set_active_well(null)
	elif flight_state in [FlightState.ORBITING, FlightState.CHARGING] and active_well.influence_at(_player.global_position) >= 0.002:
		return
	elif active_well.influence_at(_player.global_position) < 0.002:
		_set_active_well(null)

	var best: GravityWell
	var best_score: float = 0.004
	for well in wells:
		if well == launched_from or not well.has_orbit_path():
			continue
		var score: float = well.influence_at(_player.global_position)
		if score > best_score:
			best = well
			best_score = score
	if active_well == null:
		_set_active_well(best)
		return
	if best == null or best == active_well:
		_challenger = null
		_challenge_time = 0.0
		return
	if best_score <= active_well.influence_at(_player.global_position) * switch_ratio:
		_challenger = null
		_challenge_time = 0.0
		return
	if best != _challenger:
		_challenger = best
		_challenge_time = 0.0
	_challenge_time += delta
	if _challenge_time >= switch_delay:
		_set_active_well(best)


func _set_active_well(well: GravityWell) -> void:
	if active_well == well:
		if not is_instance_valid(well):
			active_well = null
			_change_flight_state(FlightState.DRIFTING)
		return
	if debug_flight_state:
		var previous_name: String = str(active_well.name) if is_instance_valid(active_well) else "none"
		var next_name: String = str(well.name) if is_instance_valid(well) else "none"
		print("Guidance well: %s -> %s" % [previous_name, next_name])
	active_well = well
	_challenger = null
	_challenge_time = 0.0
	_settled_time = 0.0
	_charged_distance = 0.0
	_charge_base_orbit_speed = 0.0
	_orbit_path_revision = 0
	_target_orbit_speed = well.base_orbit_speed if is_instance_valid(well) else 0.0
	_debug_state_log_time = 0.0
	_change_flight_state(FlightState.SETTLING if is_instance_valid(well) else FlightState.DRIFTING)


func _log_flight_state(delta: float) -> void:
	if not debug_flight_state:
		return
	_debug_state_log_time += delta
	if _debug_state_log_time < 1.0:
		return
	_debug_state_log_time = 0.0
	var source_name: String = str(launched_from.name) if is_instance_valid(launched_from) else "none"
	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		print("Flight: %s | well=none | blocked_source=%s" % [FlightState.keys()[flight_state], source_name])
		return
	var distance: float = active_well.get_nearest_orbit_distance(_player.global_position)
	var point: Vector2 = active_well.get_orbit_point(distance)
	var tangent: Vector2 = active_well.get_orbit_forward(distance) * active_well.orbit_dir
	var alignment: float = clampf(_player.velocity.normalized().dot(tangent), -1.0, 1.0)
	var drift_angle: float = rad_to_deg(acos(alignment))
	var forward_speed: float = _player.velocity.dot(tangent)
	print("Flight: %s | well=%s | path=%.1f/%.1f px | drift=%.1f/%.1f deg | forward=%.1f/%.1f px/s | settling=%.2f/%.2f s | blocked_source=%s" % [FlightState.keys()[flight_state], active_well.name, _player.global_position.distance_to(point), settle_path_tolerance, drift_angle, settle_max_drift_angle, forward_speed, settle_min_orbit_speed, _settled_time, settle_duration, source_name])
