@tool
class_name Player
extends OrbitalBody

enum DeathCause { IMPACT, FREE_FLIGHT_TIMEOUT }

signal died(impact_velocity: Vector2, cause: DeathCause)

@export_group("Launch audio")

@export_range(0.0, 6.0, 0.1) var launch_volume_variation_db: float = 2.0

@export_range(0.0, 0.25, 0.01) var launch_pitch_variation: float = 0.08

@onready var flight_controller: FlightController = $FlightController
@onready var charge_audio_controller: ChargeAudioController = $ChargeAudioController
@onready var _launch_audio: AudioStreamPlayer = $LaunchAudio
@onready var _launch_base_volume_db: float = _launch_audio.volume_db
@onready var free_flight_timeout: FreeFlightTimeoutController = $FreeFlightTimeout
@onready var visual_controller: VisualController = $VisualController
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

var is_dead: bool = false
var init_well: GravityWell

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return

	flight_controller.setup(self, well_controller, orbit_controller)
	free_flight_timeout.setup(self)
	charge_audio_controller.setup(self, flight_controller)
	visual_controller.setup(self, flight_controller)
	well_controller.well_entered.connect(_on_player_well_entered)
	flight_controller.flight_state_updated.connect(visual_controller._on_flight_state_updated)
	flight_controller.flight_state_updated.connect(_on_flight_state_updated)
	visual_controller._on_flight_state_updated(flight_controller.flight_state)

func reset_for_level(spawn_transform: Transform2D) -> void:
	super.reset_for_level(spawn_transform)
	init_well = null
	_launch_audio.stop()
	free_flight_timeout.reset()
	flight_controller.reset()
	if is_dead:
		is_dead = false
		_collision_shape.set_deferred("disabled", false)
		show()
		set_physics_process(true)

func die(impact_velocity: Vector2 = Vector2.ZERO, cause: DeathCause = DeathCause.IMPACT) -> void:
	if is_dead:
		return
	if impact_velocity.is_zero_approx():
		impact_velocity = velocity
	is_dead = true
	velocity = Vector2.ZERO
	_launch_audio.stop()
	free_flight_timeout.reset()
	set_physics_process(false)
	_collision_shape.set_deferred("disabled", true)
	hide()
	died.emit(impact_velocity, cause)

func _on_flight_state_updated(state: FlightController.FlightState) -> void:
	if state == FlightController.FlightState.LIFT_OFF and not is_dead:
		_launch_audio.volume_db = _launch_base_volume_db + randf_range(-launch_volume_variation_db, launch_volume_variation_db)
		_launch_audio.pitch_scale = 1.0 + randf_range(-launch_pitch_variation, launch_pitch_variation)
		_launch_audio.play()
		
func _on_player_well_entered(well: GravityWell):
	if not init_well:
		init_well = well

func set_orbit_direction(direction: float) -> void:
	if not is_dead:
		flight_controller.set_orbit_direction(direction)

func reverse_orbit_direction() -> void:
	set_orbit_direction(-current_direction)

func _physics_process(delta: float) -> void:
	var incoming_velocity := velocity
	super._physics_process(delta)
	if Engine.is_editor_hint() or is_dead:
		return
	for index in get_slide_collision_count():
		var collider := get_slide_collision(index).get_collider()
		print(collider)
		if collider != null:
			die(incoming_velocity)
			return

func _update_orbit(delta: float) -> void:
	if Input.is_action_just_pressed("orbit_left"):
		set_orbit_direction(-1.0)
	elif Input.is_action_just_pressed("orbit_right"):
		set_orbit_direction(1.0)
	flight_controller.update_flight(
		Input.is_action_pressed("thrust"),
		Input.is_action_just_released("thrust"),
		delta
	)

func _on_orbit_candidate_changed(previous_well: GravityWell, well: GravityWell) -> void:
	flight_controller.on_orbit_candidate_changed(previous_well, well)

func _hold_orbit_candidate() -> bool:
	return flight_controller.is_following_orbit()

func _uses_exclusive_orbit() -> bool:
	return flight_controller.is_following_orbit()

func _ignored_pull_well() -> GravityWell:
	if flight_controller.flight_state == FlightController.FlightState.LIFT_OFF and is_instance_valid(flight_controller.launched_from):
		return flight_controller.launched_from
	return null

func _should_align_to_orbit() -> bool:
	return flight_controller.is_following_orbit()

func _record_orbit_travel(distance: float) -> void:
	flight_controller.record_orbit_travel(distance)
