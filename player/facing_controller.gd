class_name FacingController
extends Node

@export_group("Free-flight spin")

@export var turn_speed: float = 0.6

@export var turn_acceleration: float = 1.5

@export_group("Orbit facing")

@export var orbit_turn_speed: float = 4.0

@export var orbit_rotation_blend_time: float = 0.25:
	set(value):
		if value > 0.0:
			orbit_rotation_blend_time = value

var _angular_velocity: float = 0.0
var _rotation_well: GravityWell
var _rotation_entry_direction: float = 0.0
var _previous_heading_error: float = 0.0
var _previous_path_spin: float = 0.0
var _previous_rotation_target: float = 0.0
var _previous_rotation_distance: float = 0.0
var _rotation_path_revision: int = 0
var _last_orbit_length: float = 0.0

var rotate_dir: float = 1.0


func reset() -> void:
	_angular_velocity = 0.0
	_rotation_well = null
	_rotation_entry_direction = 0.0
	_previous_heading_error = 0.0
	_previous_path_spin = 0.0
	_previous_rotation_target = 0.0
	_previous_rotation_distance = 0.0
	_rotation_path_revision = 0
	_last_orbit_length = 0.0
	rotate_dir = 1.0


func calculate_rotation(player: CharacterBody2D, well: GravityWell, orbit_distance: float, follows_orbit: bool, delta: float) -> float:
	if delta <= 0.0:
		return player.global_rotation
	_update_rotate_dir()

	if not is_instance_valid(well) or not follows_orbit:
		return player.global_rotation + _free_spin_step(player.velocity, delta)

	var outward: Vector2 = well.get_orbit_outward(orbit_distance)
	if outward.is_zero_approx():
		return player.global_rotation + _free_spin_step(player.velocity, delta)

	var path_revision: int = well.get_orbit_revision()
	_last_orbit_length = well.get_orbit_length()
	var along_speed: float = player.velocity.dot(well.get_orbit_forward(orbit_distance))
	var visual_distance: float = orbit_distance
	if _rotation_well == well and _rotation_path_revision == path_revision:
		visual_distance = _previous_rotation_distance + along_speed * delta
		var length: float = well.get_orbit_length()
		var phase_error: float = wrapf(orbit_distance - visual_distance, -length * 0.5, length * 0.5)
		var phase_response: float = 1.0 - exp(-delta / (orbit_rotation_blend_time * 0.2))
		visual_distance += phase_error * phase_response
	var blend_distance: float = well.base_orbit_speed * orbit_rotation_blend_time * 0.5
	var target_angle: float = well.get_smoothed_orbit_normal_angle(visual_distance, blend_distance) + PI / 2.0
	var target_angle_change: float = 0.0
	var new_path: bool = _rotation_well != well or _rotation_path_revision != path_revision
	if new_path:
		_rotation_well = well
		_rotation_path_revision = path_revision
		_rotation_entry_direction = rotate_dir
		_previous_heading_error = angle_difference(player.global_rotation, target_angle)
		var next_angle: float = well.get_smoothed_orbit_normal_angle(visual_distance + along_speed * delta, blend_distance) + PI / 2.0
		_previous_path_spin = (next_angle - target_angle) / delta
	else:
		var previous_target_now: float = well.get_smoothed_orbit_normal_angle(_previous_rotation_distance, blend_distance) + PI / 2.0
		target_angle_change = target_angle - previous_target_now
		target_angle_change += angle_difference(_previous_rotation_target, previous_target_now)
	_previous_rotation_target = target_angle
	_previous_rotation_distance = visual_distance
	if new_path:
		return player.global_rotation + _angular_velocity * delta

	var movement_speed: float = player.velocity.length()
	var speed_multiplier: float = maxf(movement_speed / well.base_orbit_speed, 1.0)
	var average_orbit_spin: float = TAU * movement_speed / well.get_orbit_length()
	var ordinary_spin: float = maxf(average_orbit_spin, absf(turn_speed))
	var alignment_limit: float = minf(maxf(orbit_turn_speed, 0.0) * speed_multiplier, ordinary_spin)
	var heading_error: float = angle_difference(player.global_rotation + target_angle_change, target_angle)
	
	var alignment_spin: float = clampf(heading_error * ordinary_spin, -alignment_limit, alignment_limit)
	var path_spin: float = target_angle_change / delta
	var target_spin: float = path_spin + alignment_spin

	var crossed_heading: bool = heading_error * _previous_heading_error <= 0.0 and absf(heading_error - _previous_heading_error) < PI
	if is_zero_approx(heading_error) or crossed_heading:
		_rotation_entry_direction = 0.0
	_previous_heading_error = heading_error
	if _rotation_entry_direction != 0.0:
		target_spin = _rotation_entry_direction * maxf(target_spin * _rotation_entry_direction, 0.0)

	var spin_change: float = maxf(turn_acceleration, 0.0) * speed_multiplier * speed_multiplier * delta
	spin_change += absf(path_spin - _previous_path_spin)
	_angular_velocity = move_toward(_angular_velocity, target_spin, spin_change)
	_previous_path_spin = path_spin
	_update_rotate_dir()
	return player.global_rotation + _angular_velocity * delta


func _free_spin_step(velocity: Vector2, delta: float) -> float:
	if _rotation_path_revision != 0:
		_rotation_well = null
		_rotation_path_revision = 0
		_rotation_entry_direction = 0.0
		_previous_heading_error = 0.0
		_previous_path_spin = 0.0
		return _angular_velocity * delta

	var target_spin: float = turn_speed * rotate_dir
	if _last_orbit_length > 0.0:
		target_spin = TAU * velocity.length() / _last_orbit_length * rotate_dir
	_angular_velocity = move_toward(_angular_velocity, target_spin, maxf(turn_acceleration, 0.0) * delta)
	_update_rotate_dir()
	return _angular_velocity * delta


func _update_rotate_dir() -> void:
	if _angular_velocity != 0.0:
		rotate_dir = signf(_angular_velocity)
