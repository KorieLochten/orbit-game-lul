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

@export_range(0.0, 2.0, 0.05, "or_greater") var launch_duration: float = 1:
	set(value):
		launch_duration = maxf(value, 0.0)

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
var orbit_well: GravityWell:
	get:
		return _orbit_controller.orbit_well if is_instance_valid(_orbit_controller) else null
var active_well: GravityWell:
	get:
		return _orbit_controller.active_well if is_instance_valid(_orbit_controller) else null
		
var launch_time_left: float = 0.0

var orbit_distance: float:
	get:
		return _orbit_controller.orbit_distance if is_instance_valid(_orbit_controller) else 0.0

var _body: OrbitalBody
var _orbit_controller: OrbitController
var _well_controller: WellController
var _last_orbit_well: GravityWell
var _charged_distance: float = 0.0
var _charge_base_orbit_speed: float = 0.0

var _debug_state_log_time: float = 0.0

func setup(body: OrbitalBody, well_controller: WellController, orbit_controller: OrbitController) -> void:
	_body = body
	_well_controller = well_controller
	_orbit_controller = orbit_controller
	_orbit_controller.orbit_changed.connect(_on_orbit_changed)

func reset() -> void:
	_last_orbit_well = null
	launched_from = null
	launch_time_left = 0.0
	_charged_distance = 0.0
	_charge_base_orbit_speed = 0.0
	_debug_state_log_time = 0.0
	if is_instance_valid(_orbit_controller):
		_orbit_controller.set_well(null)
	_change_flight_state(FlightState.FREE_FLIGHT)

func update_flight(is_thrusting: bool, thrust_just_released: bool, delta: float) -> void:
	_update_state(delta, is_thrusting, thrust_just_released)


func is_following_orbit() -> bool:
	return is_instance_valid(active_well) and flight_state in [FlightState.ORBITING, FlightState.CHARGING]

func get_charge_fraction() -> float:
	if flight_state != FlightState.CHARGING or max_charge_amplifier <= 1.0:
		return 0.0
	return (get_charge_amplifier() - 1.0) / (max_charge_amplifier - 1.0)

func get_charge_amplifier() -> float:
	if not is_instance_valid(active_well) or not is_instance_valid(_body):
		return 1.0
	var orbit_length: float = active_well.get_orbit_length(_body.orbit_path_offset)
	if orbit_length <= 0.0:
		return 1.0
	var laps_charged: float = maxf(_charged_distance, 0.0) / orbit_length
	return minf(1.0 + charge_amplifier_per_lap * laps_charged, max_charge_amplifier)

func set_orbit_direction(direction: float) -> void:
	if flight_state != FlightState.ORBITING or not is_instance_valid(active_well) or is_zero_approx(direction):
		return
	var next_direction: float = -1.0 if direction < 0.0 else 1.0
	if _body.current_direction == next_direction:
		return
	_body.current_direction = next_direction
	_charged_distance = 0.0
	_orbit_controller.target_speed = active_well.base_orbit_speed

func record_orbit_travel(forward_distance: float) -> void:
	if flight_state != FlightState.CHARGING or not is_instance_valid(active_well):
		return
	if active_well.get_distance_to_orbit(_body.global_position, _body.orbit_path_offset) <= _orbit_controller.settle_path_tolerance:
		_charged_distance = maxf(_charged_distance + forward_distance, 0.0)

func on_orbit_candidate_changed(previous_well: GravityWell, well: GravityWell) -> void:
	if flight_state == FlightState.LIFT_OFF:
		return
	_orbit_controller.set_well(well)
	_charged_distance = 0.0
	_charge_base_orbit_speed = 0.0
	_debug_state_log_time = 0.0
	if debug_flight_state and previous_well != well:
		var previous_path: String = str(previous_well.get_path()) if is_instance_valid(previous_well) else "none"
		var next_path: String = str(well.get_path()) if is_instance_valid(well) else "none"
		print("Guidance well: %s -> %s" % [previous_path, next_path])

	if is_instance_valid(active_well):
		if well != _last_orbit_well:
			var forward: Vector2 = well.get_orbit_forward(orbit_distance, _body.orbit_path_offset)
			var relative_velocity: Vector2 = _body.velocity - well.get_source_velocity()
			var along_speed: float = relative_velocity.dot(forward)
			if not is_zero_approx(along_speed):
				_body.current_direction = -1.0 if along_speed < 0.0 else 1.0
		_change_flight_state(FlightState.SETTLING)
	else:
		_change_flight_state(FlightState.FREE_FLIGHT)

func _on_orbit_changed(_previous_well: GravityWell, well: GravityWell) -> void:
	if well != null:
		_last_orbit_well = well
		launched_from = null
		_change_flight_state(FlightState.ORBITING)
	elif flight_state != FlightState.LIFT_OFF:
		_change_flight_state(FlightState.SETTLING if active_well != null else FlightState.FREE_FLIGHT)

func _update_state(delta: float, is_thrusting: bool, thrust_just_released: bool) -> void:
	if flight_state == FlightState.LIFT_OFF:
		launch_time_left = maxf(launch_time_left - delta, 0.0)
		if launch_time_left <= 0.0:
			launched_from = null
			_change_flight_state(FlightState.FREE_FLIGHT)
			on_orbit_candidate_changed(null, _well_controller.candidate_well)
		return
	if flight_state == FlightState.FREE_FLIGHT:
		return

	if not is_instance_valid(active_well) or not active_well.has_orbit_path():
		_orbit_controller.set_well(null)
		_change_flight_state(FlightState.FREE_FLIGHT)
		return

	match flight_state:
		FlightState.SETTLING:
			pass
		FlightState.ORBITING:
			_orbit_controller.target_speed = active_well.base_orbit_speed
			if is_thrusting:
				_begin_charging()
		FlightState.CHARGING:
			_update_charging()
			if thrust_just_released:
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

func _begin_charging() -> void:
	_charged_distance = 0.0
	
	_charge_base_orbit_speed = active_well.base_orbit_speed
	_change_flight_state(FlightState.CHARGING)

func _update_charging() -> void:
	_orbit_controller.target_speed = _charge_base_orbit_speed * get_charge_amplifier()

func _release_orbit() -> void:
	launched_from = active_well
	launch_time_left = launch_duration
	_change_flight_state(FlightState.LIFT_OFF)
