class_name FacingController
extends Node

@export_group("Free-flight spin")
@export_range(0.0, 10.0, 0.1, "or_greater") var free_spin_speed: float = 0.6

@export_group("Facing response")
@export_range(0.0, 64.0, 0.1, "or_greater") var angular_acceleration: float = 32.0
@export_range(0.0, 10.0, 0.1, "or_greater") var max_alignment_spin: float = 4.0

@export_range(0.01, 2.0, 0.01, "or_greater") var alignment_response_time: float = 0.2
@export_range(0.1, 2.0, 0.05, "or_greater") var alignment_damping: float = 0.65

var _angular_velocity: float = 0.0
var _spin_direction: float = 1.0


func reset() -> void:
	_angular_velocity = 0.0
	_spin_direction = 1.0

func calculate_rotation(body: OrbitalBody, target_up: Vector2, delta: float, path_spin: float = 0.0, speed_multiplier: float = 1.0) -> float:
	if delta <= 0.0:
		return body.global_rotation

	var acceleration: float = maxf(angular_acceleration, 0.0)
	var target_spin: float
	if not target_up.is_zero_approx():
		var multiplier: float = maxf(speed_multiplier, 1.0)
		acceleration *= multiplier * multiplier
		var target_angle: float = target_up.angle() - Vector2.UP.angle()

		var heading_error: float = angle_difference(body.global_rotation + path_spin * delta, target_angle)
		var response_time: float = maxf(alignment_response_time, 0.01) / multiplier
		var correction_limit: float = maxf(max_alignment_spin, 0.0) * multiplier
		var correction_spin: float = clampf(heading_error / response_time, -correction_limit, correction_limit)

		var damping: float = maxf(alignment_damping, 0.1)
		var spin_response_time: float = response_time / (4.0 * damping * damping)
		var spin_blend: float = 1.0 - exp(-delta / spin_response_time)
		target_spin = lerpf(_angular_velocity, path_spin + correction_spin, spin_blend)
	else:
		var spin_speed: float = maxf(absf(_angular_velocity), maxf(free_spin_speed, 0.0))
		target_spin = spin_speed * _spin_direction

	_angular_velocity = move_toward(_angular_velocity, target_spin, acceleration * delta)
	if not is_zero_approx(_angular_velocity):
		_spin_direction = signf(_angular_velocity)
	return body.global_rotation + _angular_velocity * delta
