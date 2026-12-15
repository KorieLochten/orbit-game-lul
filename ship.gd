class_name OrbitShip
extends CharacterBody2D

@export_group("Flight")
@export var turn_speed: float = 0.6
@export var turn_acceleration: float = 1.5
@export var initial_velocity: Vector2 = Vector2(150.0, 0.0)

@export_group("Orbit feel")
@export_range(0.0, 1.0) var orbit_assistance: float = 1.0
@export var orbit_turn_speed: float = 2.0
@export var radius_stiffness: float = 4.0
@export var radial_damping: float = 4.0

@export var orbit_speed_follow_rate: float = 2.8

@export var max_orbit_correction_acceleration: float = 1200.0

@export_group("Charging")
@export var charge_amplifier_per_lap: float = 1.0:
	set(value):
		charge_amplifier_per_lap = maxf(value, 0.0)
		
@export var max_charge_amplifier: float = 4.0:
	set(value):
		max_charge_amplifier = maxf(value, 1.0)

@export_group("Settling")
@export var settle_radius_tolerance: float = 8.0
@export var settle_radial_speed: float = 12.0
@export var settle_speed_tolerance: float = 12.0
@export var settle_duration: float = 0.3

@export_group("Well transfers")
@export var switch_ratio: float = 1.3
@export var switch_delay: float = 0.2


var launched_from: GravityWell
var active_well: GravityWell

var rotate_dir: float = 1.0
var _challenger: GravityWell
var _challenge_time: float = 0.0
var _angular_velocity: float = 0.0
var _rotation_well: GravityWell
var _rotation_entry_direction: float = 0.0
var _rotation_angle_remaining: float = 0.0
var _previous_rotation_target: float = 0.0

var _charging_origin_angle: float = 0.0
var _charging_previous_angle: float = 0.0
var _charging_angle_travelled: float = 0.0
var _charge_base_orbit_speed: float = 0.0
var _target_orbit_speed: float = 0.0
var _settled_time: float = 0.0

enum FlightState {
	DRIFTING, # I just be drifting I don't know, drifting makes it sound very exciting, but it is just vibing
	ORBITING,
	CHARGING,
}

var flight_state: FlightState = FlightState.DRIFTING

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	velocity = initial_velocity
	
func _physics_process(delta: float) -> void:
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well):
			wells.append(well)
	
	_select_well(wells, delta)
	update_state(delta)
	velocity += calculate_acceleration(wells, delta) * delta
	move_and_slide()
	_update_rotation(delta)
	queue_redraw()
	
func update_state(delta: float) -> void:
	if not is_instance_valid(active_well):
		flight_state = FlightState.DRIFTING
		_settled_time = 0.0
		return

	var is_thrusting: bool = Input.is_action_pressed("thrust")
	match flight_state:
		FlightState.ORBITING:
			if is_thrusting:
				_begin_charging()
		FlightState.CHARGING:
			_update_charging()
			if not is_thrusting:
				_release_orbit()
		FlightState.DRIFTING:
			if _is_orbiting():
				_settled_time += delta
				if _settled_time >= settle_duration:
					flight_state = FlightState.ORBITING
			else:
				_settled_time = 0.0

func _begin_charging() -> void:
	var offset: Vector2 = global_position - active_well.global_position
	_charging_origin_angle = offset.angle()
	_charging_previous_angle = _charging_origin_angle
	_charging_angle_travelled = 0.0
	
	_charge_base_orbit_speed = active_well.base_orbit_speed
	flight_state = FlightState.CHARGING

func _update_charging() -> void:
	var offset: Vector2 = global_position - active_well.global_position
	var current_angle: float = offset.angle()
	
	_charging_angle_travelled += angle_difference(_charging_previous_angle, current_angle) * active_well.orbit_dir
	_charging_previous_angle = current_angle

	var laps_charged: float = maxf(_charging_angle_travelled, 0.0) / TAU
	var charge_amplifier: float = minf(1.0 + charge_amplifier_per_lap * laps_charged, max_charge_amplifier)
	_target_orbit_speed = _charge_base_orbit_speed * charge_amplifier

func _release_orbit() -> void:
	launched_from = active_well
	_set_active_well(null)
	flight_state = FlightState.DRIFTING

func _is_orbiting() -> bool:
	if not is_instance_valid(active_well):
		return false
		
	var offset: Vector2 = global_position - active_well.global_position
	var radius: float = offset.length()
	if radius < 0.001:
		return false

	var outward: Vector2 = offset / radius
	var tangent: Vector2 = active_well.get_orbit_tangent(global_position)
	return (
		absf(radius - active_well.get_scaled_orbit_radius()) < settle_radius_tolerance
		and absf(velocity.dot(outward)) < settle_radial_speed
		and absf(velocity.dot(tangent) - active_well.base_orbit_speed) < settle_speed_tolerance
	)

func _update_rotation(delta: float) -> void:
	if delta <= 0.0:
		return
	_update_rotate_dir()
	if not is_instance_valid(active_well) or not flight_state in [FlightState.ORBITING, FlightState.CHARGING]:
		_update_free_spin(delta)
		return

	var offset: Vector2 = global_position - active_well.global_position
	if offset.length_squared() < 0.0001:
		_update_free_spin(delta)
		return

	var outward: Vector2 = offset.normalized()
	var target_angle: float = Vector2.UP.angle_to(outward)
	var tangent: Vector2 = Vector2(-outward.y, outward.x)
	var orbit_angular_velocity: float = velocity.dot(tangent) / maxf(offset.length(), 1.0)
	var target_angle_change: float = 0.0
	if _rotation_well != active_well:
		_rotation_well = active_well
		_rotation_entry_direction = rotate_dir
		var heading_difference: float = angle_difference(global_rotation, target_angle)
		_rotation_angle_remaining = 0.0 if is_zero_approx(heading_difference) else fposmod(heading_difference * _rotation_entry_direction, TAU)
	else:
		target_angle_change = angle_difference(_previous_rotation_target, target_angle)
		orbit_angular_velocity = target_angle_change / delta
	_previous_rotation_target = target_angle

	_rotation_angle_remaining += target_angle_change * _rotation_entry_direction
	if _rotation_angle_remaining <= 0.0:
		_rotation_entry_direction = 0.0

	var catchup_limit: float = maxf(orbit_turn_speed, 0.0)
	var target_spin: float
	if _rotation_entry_direction != 0.0:
		var remaining: float = maxf(_rotation_angle_remaining - orbit_angular_velocity * delta * _rotation_entry_direction, 0.0)
		var max_spin: float = absf(orbit_angular_velocity) + catchup_limit
		var catchup_speed: float = _rotation_catchup_speed(remaining, max_spin)
		target_spin = orbit_angular_velocity + _rotation_entry_direction * catchup_speed
		target_spin = _rotation_entry_direction * maxf(target_spin * _rotation_entry_direction, 0.0)
		target_spin = clampf(target_spin, -max_spin, max_spin)
	else:
		var heading_error: float = wrapf(angle_difference(global_rotation, target_angle) - orbit_angular_velocity * delta, -PI, PI)
		var catchup_speed: float = _rotation_catchup_speed(absf(heading_error), catchup_limit)
		target_spin = orbit_angular_velocity + signf(heading_error) * catchup_speed

	_angular_velocity = move_toward(_angular_velocity, target_spin, maxf(turn_acceleration, 0.0) * delta)
	_update_rotate_dir()
	var rotation_step: float = _angular_velocity * delta
	global_rotation += rotation_step
	_rotation_angle_remaining -= rotation_step * _rotation_entry_direction
	if _rotation_angle_remaining <= 0.0:
		_rotation_entry_direction = 0.0

func _update_free_spin(delta: float) -> void:
	_rotation_well = null
	_rotation_entry_direction = 0.0

	var target_spin: float = turn_speed * rotate_dir
	_angular_velocity = move_toward(_angular_velocity, target_spin, maxf(turn_acceleration, 0.0) * delta)
	_update_rotate_dir()
	global_rotation += _angular_velocity * delta

func _update_rotate_dir() -> void:
	if _angular_velocity != 0.0:
		rotate_dir = signf(_angular_velocity)

func _rotation_catchup_speed(angle_distance: float, max_speed: float) -> float:
	return minf(max_speed, sqrt(2.0 * maxf(turn_acceleration, 0.0) * angle_distance))
		
func calculate_acceleration(wells: Array[GravityWell], delta: float) -> Vector2:
	if is_instance_valid(active_well) and flight_state in [FlightState.ORBITING, FlightState.CHARGING]:
		return _orbit_acceleration(active_well, delta)

	var acceleration := Vector2.ZERO
	for well in wells:
		acceleration += well.pull_at(global_position)

	if is_instance_valid(active_well):
		var blend: float = orbit_assistance * active_well.capture_at(global_position)
		var capture_acceleration: Vector2 = _orbit_acceleration(active_well, delta).limit_length(max_orbit_correction_acceleration)
		acceleration += (capture_acceleration - active_well.pull_at(global_position)) * blend
	return acceleration
	
func _orbit_acceleration(well: GravityWell, delta: float) -> Vector2:
	var offset: Vector2 = global_position - well.global_position
	var radius: float = maxf(offset.length(), 1.0)
	var outward: Vector2 = offset / radius
	
	if offset.length_squared() < 0.0001:
		outward = Vector2.RIGHT

	var tangent: Vector2 = well.get_orbit_tangent(global_position)
	var radial_speed: float = velocity.dot(outward)
	var current_orbit_speed: float = velocity.dot(tangent)
	var attached: bool = flight_state in [FlightState.ORBITING, FlightState.CHARGING]
	var expected_radial_speed: float = 0.0
	if attached and delta > 0.0:
		expected_radial_speed = _circle_step_radial_speed(current_orbit_speed, radius, delta)

	var turning_acceleration: Vector2 = -outward * current_orbit_speed * current_orbit_speed / maxf(radius, 32.0)
	var radial_correction: float = -radius_stiffness * (radius - well.get_scaled_orbit_radius())
	radial_correction -= radial_damping * (radial_speed - expected_radial_speed)
	
	var speed_difference: float = _target_orbit_speed - current_orbit_speed
	var along_orbit_acceleration: float = speed_difference * orbit_speed_follow_rate
	var correction_acceleration: Vector2 = outward * radial_correction + tangent * along_orbit_acceleration
	correction_acceleration = correction_acceleration.limit_length(max_orbit_correction_acceleration)
	if attached and delta > 0.0:
		var next_orbit_speed: float = current_orbit_speed + correction_acceleration.dot(tangent) * delta
		var next_radial_speed: float = _circle_step_radial_speed(next_orbit_speed, radius, delta)
		turning_acceleration = -outward * (expected_radial_speed + next_radial_speed) / delta
	return turning_acceleration + correction_acceleration

func _circle_step_radial_speed(speed: float, radius: float, delta: float) -> float:
	var sideways_step: float = speed * delta
	var remaining: float = maxf(radius * radius - sideways_step * sideways_step, 0.0)
	return speed * speed * delta / (radius + sqrt(remaining))

func _set_active_well(well: GravityWell) -> void:
	active_well = well
	_challenger = null
	_challenge_time = 0.0
	_settled_time = 0.0
	_charging_angle_travelled = 0.0
	flight_state = FlightState.DRIFTING
	_target_orbit_speed = well.base_orbit_speed if is_instance_valid(well) else 0.0

func _select_well(wells: Array[GravityWell], delta: float) -> void:
	if not is_instance_valid(active_well) or not wells.has(active_well):
		_set_active_well(null)
	elif flight_state in [FlightState.ORBITING, FlightState.CHARGING]:
		return
	elif active_well.influence_at(global_position) < 0.002:
		_set_active_well(null)

	var best: GravityWell
	var best_score: float = 0.004
	for well in wells:
		if well == launched_from:
			continue
		var score: float = well.influence_at(global_position)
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
	if best_score <= active_well.influence_at(global_position) * switch_ratio:
		_challenger = null
		_challenge_time = 0.0
		return
	if best != _challenger:
		_challenger = best
		_challenge_time = 0.0
	_challenge_time += delta
	if _challenge_time >= switch_delay:
		_set_active_well(best)


func _on__pressed() -> void:
	pass # Replace with function body.
