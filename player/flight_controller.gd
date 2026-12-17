class_name FlightController
extends Node

@export_group("Charging")

@export var charge_amplifier_per_lap: float = 1.0:
	set(value):
		charge_amplifier_per_lap = maxf(value, 0.0)

@export var max_charge_amplifier: float = 4.0:
	set(value):
		max_charge_amplifier = maxf(value, 1.0)

@export_group("Launching")

@export_range(0.0, 2.0, 0.05, "or_greater") var launch_duration: float = 0.4:
	set(value):
		launch_duration = maxf(value, 0.0)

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

@export_group("Debug")

@export var debug_flight_state: bool = false

enum FlightState {
	FREE_FLIGHT,
	LIFT_OFF,
	SETTLING,
	ORBITING,
	CHARGING
}

signal flight_state_updated(value: FlightState)

var flight_state: FlightState = FlightState.FREE_FLIGHT
var launched_from: GravityWell
var active_well: GravityWell:
	get:
		return _orbit_controller.active_well if is_instance_valid(_orbit_controller) else null
		
var launch_time_left: float = 0.0

var orbit_distance: float:
	get:
		return _orbit_controller.orbit_distance if is_instance_valid(_orbit_controller) else 0.0

var _body: OrbitalBody
var _orbit_controller: OrbitController
var _charged_distance: float = 0.0
var _charge_base_orbit_speed: float = 0.0
var _settled_time: float = 0.0

var _debug_state_log_time: float = 0.0


# I really don't like drilling, this reminds me of doing react props, sort of have a better context, but it is fine, like drilling from the top not the best but
func setup(body: OrbitalBody, controller: OrbitController) -> void:
	if is_instance_valid(_orbit_controller) and _orbit_controller.well_changed.is_connected(_on_well_changed):
		_orbit_controller.well_changed.disconnect(_on_well_changed)
	_body = body
	_orbit_controller = controller
	_orbit_controller.well_changed.connect(_on_well_changed)
	_on_well_changed(null, active_well)


func reset() -> void:
	launched_from = null
	launch_time_left = 0.0
	_charged_distance = 0.0
	_charge_base_orbit_speed = 0.0
	_settled_time = 0.0
	_debug_state_log_time = 0.0
	if is_instance_valid(_orbit_controller):
		_orbit_controller.set_well(null)
	_change_flight_state(FlightState.FREE_FLIGHT)

func update_flight(wells: Array[GravityWell], is_thrusting: bool, delta: float) -> void:
	var was_lifting_off: bool = flight_state == FlightState.LIFT_OFF
	if was_lifting_off:
		_update_state(delta, is_thrusting)

	if flight_state != FlightState.LIFT_OFF:
		_orbit_controller.update_well_selection(wells, delta, null, is_following_orbit())
		if not was_lifting_off:
			_update_state(delta, is_thrusting)
	_log_flight_state(delta)

func is_following_orbit() -> bool:
	return is_instance_valid(active_well) and flight_state in [FlightState.ORBITING, FlightState.CHARGING]

func record_orbit_travel(forward_distance: float) -> void:
	if flight_state != FlightState.CHARGING or not is_instance_valid(active_well):
		return
	if active_well.get_distance_to_orbit(_body.global_position) <= settle_path_tolerance:
		_charged_distance += forward_distance

func _on_well_changed(previous_well: GravityWell, well: GravityWell) -> void:
	if debug_flight_state:
		var previous_name: String = str(previous_well.name) if is_instance_valid(previous_well) else "none"
		var next_name: String = str(well.name) if is_instance_valid(well) else "none"
		print("Guidance well: %s -> %s" % [previous_name, next_name])
	_settled_time = 0.0
	_charged_distance = 0.0
	_charge_base_orbit_speed = 0.0
	_debug_state_log_time = 0.0

	if flight_state == FlightState.LIFT_OFF:
		if is_instance_valid(well):
			_orbit_controller.set_well(null)
		return
	if is_instance_valid(well) and well.has_orbit_path():
		_change_flight_state(FlightState.SETTLING)
	else:
		_change_flight_state(FlightState.FREE_FLIGHT)

func _update_state(delta: float, is_thrusting: bool) -> void:
	if flight_state == FlightState.LIFT_OFF:
		launch_time_left = maxf(launch_time_left - delta, 0.0)
		if launch_time_left <= 0.0:
			launched_from = null
			_change_flight_state(FlightState.FREE_FLIGHT)
		return
	if flight_state == FlightState.FREE_FLIGHT:
		return

	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		_orbit_controller.set_well(null)
		_settled_time = 0.0
		_change_flight_state(FlightState.FREE_FLIGHT)
		return

	match flight_state:
		FlightState.SETTLING:
			var following_orbit: bool = _is_orbiting()
			if following_orbit:
				_settled_time += delta
			else:
				_settled_time = maxf(_settled_time - delta, 0.0)
			if following_orbit and _settled_time >= settle_duration:
				_finish_settling()
		FlightState.ORBITING:
			_orbit_controller.target_speed = active_well.base_orbit_speed
			if is_thrusting:
				_begin_charging()
		FlightState.CHARGING:
			_update_charging()
			if not is_thrusting:
				_release_orbit()

func _change_flight_state(next_state: FlightState) -> void:
	if flight_state == next_state:
		return
	var previous_state: FlightState = flight_state
	flight_state = next_state
	if next_state == FlightState.LIFT_OFF:
		_orbit_controller.set_well(null)
	if debug_flight_state:
		var well_name: String = str(active_well.name) if is_instance_valid(active_well) else "none"
		print("Flight: %s -> %s | well=%s" % [FlightState.keys()[previous_state], FlightState.keys()[next_state], well_name])
	flight_state_updated.emit(next_state)

func _finish_settling() -> void:
	_orbit_controller.sync_path_progress()
	_orbit_controller.target_speed = active_well.base_orbit_speed
	launched_from = null
	_change_flight_state(FlightState.ORBITING)


func _begin_charging() -> void:
	_charged_distance = 0.0
	
	_charge_base_orbit_speed = active_well.base_orbit_speed
	_change_flight_state(FlightState.CHARGING)


func _update_charging() -> void:
	var laps_charged: float = maxf(_charged_distance, 0.0) / active_well.get_orbit_length()
	var charge_amplifier: float = minf(1.0 + charge_amplifier_per_lap * laps_charged, max_charge_amplifier)
	_orbit_controller.target_speed = _charge_base_orbit_speed * charge_amplifier


func _release_orbit() -> void:
	launched_from = active_well
	_settled_time = 0.0
	launch_time_left = launch_duration
	_change_flight_state(FlightState.LIFT_OFF)

func _is_orbiting() -> bool:
	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		return false
	var distance: float = active_well.get_nearest_orbit_distance(_body.global_position)
	var point: Vector2 = active_well.get_orbit_point(distance)
	var tangent: Vector2 = active_well.get_orbit_forward(distance) * active_well.orbit_dir
	var relative_velocity: Vector2 = _body.velocity - active_well.get_source_velocity()
	var alignment: float = relative_velocity.normalized().dot(tangent)

	return (
		_body.global_position.distance_to(point) < settle_path_tolerance
		and alignment >= cos(deg_to_rad(settle_max_drift_angle))
		and relative_velocity.dot(tangent) > settle_min_orbit_speed
	)


func _log_flight_state(delta: float) -> void:
	if not debug_flight_state:
		return
	_debug_state_log_time += delta
	if _debug_state_log_time < 1.0:
		return
	_debug_state_log_time = 0.0
	var source_name: String = str(launched_from.name) if is_instance_valid(launched_from) else "none"
	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		print("Flight: %s | well=none | blocked_source=%s | launch_time_left=%s" % [FlightState.keys()[flight_state], source_name, launch_time_left])
		return
	var distance: float = active_well.get_nearest_orbit_distance(_body.global_position)
	var point: Vector2 = active_well.get_orbit_point(distance)
	var tangent: Vector2 = active_well.get_orbit_forward(distance) * active_well.orbit_dir
	var relative_velocity: Vector2 = _body.velocity - active_well.get_source_velocity()
	var alignment: float = clampf(relative_velocity.normalized().dot(tangent), -1.0, 1.0)
	var drift_angle: float = rad_to_deg(acos(alignment))
	var forward_speed: float = relative_velocity.dot(tangent)
	print("Flight: %s | well=%s | path=%.1f/%.1f px | drift=%.1f/%.1f deg | forward=%.1f/%.1f px/s | settling=%.2f/%.2f s | blocked_source=%s | angle=%s" % [FlightState.keys()[flight_state], active_well.name, _body.global_position.distance_to(point), settle_path_tolerance, drift_angle, settle_max_drift_angle, forward_speed, settle_min_orbit_speed, _settled_time, settle_duration, source_name, _body.global_rotation])
