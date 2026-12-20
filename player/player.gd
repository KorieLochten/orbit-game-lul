@tool
class_name Player
extends OrbitalBody

signal died(cause: StringName, impact_velocity: Vector2)

@onready var flight_controller: FlightController = $FlightController
@onready var visual_controller: VisualController = $VisualController
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

var is_dead: bool = false

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return

	flight_controller.setup(self, well_controller, orbit_controller)
	visual_controller.setup(self, flight_controller)
	flight_controller.flight_state_updated.connect(visual_controller._on_flight_state_updated)
	visual_controller._on_flight_state_updated(flight_controller.flight_state)

func reset_for_level(spawn_transform: Transform2D) -> void:
	super.reset_for_level(spawn_transform)
	flight_controller.reset()
	if is_dead:
		is_dead = false
		_collision_shape.set_deferred("disabled", false)
		show()
		set_physics_process(true)

func die(cause: StringName = &"hazard", impact_velocity: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	if impact_velocity.is_zero_approx():
		impact_velocity = velocity
	is_dead = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	_collision_shape.set_deferred("disabled", true)
	hide()
	died.emit(cause, impact_velocity)

func _physics_process(delta: float) -> void:
	var incoming_velocity := velocity
	super._physics_process(delta)
	if Engine.is_editor_hint() or is_dead:
		return
	for index in get_slide_collision_count():
		var asteroid := get_slide_collision(index).get_collider() as BeltObject
		if asteroid != null:
			die(asteroid.object_id, incoming_velocity)
			return

func _update_orbit(delta: float) -> void:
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
