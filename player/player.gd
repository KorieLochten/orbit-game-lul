class_name Player
extends CharacterBody2D


@export var initial_velocity: Vector2 = Vector2(150.0, 0.0)

@onready var flight_controller: FlightController = $FlightController
@onready var facing_controller: FacingController = $FacingController
@onready var visual_controller: VisualController = $VisualController
@onready var _camera: Camera2D = $Camera2D

var _world: OrbitWorld

func setup(world: OrbitWorld) -> void:
	_world = world

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	velocity = initial_velocity
	flight_controller.setup(self)
	flight_controller.flight_state_updated.connect(visual_controller._on_flight_state_updated)


func reset_for_level(spawn_transform: Transform2D) -> void:
	global_position = spawn_transform.origin
	global_rotation = spawn_transform.get_rotation()
	velocity = initial_velocity
	flight_controller.reset()
	facing_controller.reset()
	_camera.reset_smoothing()


func _physics_process(delta: float) -> void:
	var wells: Array[GravityWell] = []
	if is_instance_valid(_world):
		wells = _world.get_gravity_wells()
	var is_thrusting: bool = Input.is_action_pressed("thrust")

	flight_controller.update_flight(wells, is_thrusting, delta)

	var previous_position: Vector2 = global_position
	velocity += flight_controller.calculate_acceleration(wells) * delta
	move_and_slide()
	flight_controller.record_movement(previous_position)

	global_rotation = facing_controller.calculate_rotation(
		self,
		flight_controller.active_well,
		flight_controller.orbit_distance,
		flight_controller.is_following_orbit(),
		delta
	)
