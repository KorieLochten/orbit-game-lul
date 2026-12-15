class_name OrbitShip
extends CharacterBody2D


@export_group("Flight")
@export var thrust_strength: float = 550.0
@export var turn_speed: float = 3.5
@export var initial_velocity: Vector2 = Vector2(150.0, 0.0)

@export_group("Orbit feel")
@export_range(0.0, 1.0) var orbit_assistance: float = 1.0
@export var radius_stiffness: float = 4.0
@export var radial_damping: float = 4.0
@export var speed_response: float = 2.8
@export var max_orbit_acceleration: float = 1200.0
@export_range(0.0, 1.0) var assistance_while_thrusting: float = 0.06

@export_group("Well transfers")
@export var switch_ratio: float = 1.3
@export var switch_delay: float = 0.2

var active_well: GravityWell
var orbit_direction: float = 1.0
var _challenger: GravityWell
var _challenge_time: float = 0.0
var _thrust_blend: float = 0.0

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	velocity = initial_velocity
	

func _physics_process(delta: float) -> void:
	global_rotation += Input.get_axis("turn_left", "turn_right") * turn_speed * delta
	var throttle: float = Input.get_action_strength("thrust")
	
	var forward: Vector2 = Vector2.RIGHT.rotated(global_rotation)
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well):
			wells.append(well)
	
	_select_well(wells, delta)
	velocity += calculate_acceleration(wells, forward * throttle, delta) * delta
	move_and_slide()
	queue_redraw()

func calculate_acceleration(wells: Array[GravityWell], thrust_input: Vector2, delta: float) -> Vector2:
	var acceleration := Vector2.ZERO
	for well in wells:
		acceleration += well.pull_at(global_position)

	var fade = 1.0 - exp(-delta / maxf(0.1, 0.001))
	_thrust_blend = lerpf(_thrust_blend, clampf(thrust_input.length(), 0.0, 1.0), fade)
	
	if is_instance_valid(active_well):
		var blend: float = orbit_assistance * active_well.capture_at(global_position)
		blend *= lerpf(1.0, assistance_while_thrusting, _thrust_blend)
		acceleration += (_orbit_acceleration(active_well) - active_well.pull_at(global_position)) * blend
	return acceleration + thrust_input.limit_length(1.0) * thrust_strength
	
func _orbit_acceleration(well: GravityWell) -> Vector2:
	var offset: Vector2 = global_position - well.global_position
	var radius: float = maxf(offset.length(), 1.0)
	var outward: Vector2 = offset / radius
	
	if offset.length_squared() < 0.0001:
		outward = Vector2.RIGHT

	var tangent: Vector2 = Vector2(-outward.y, outward.x) * orbit_direction
	var radial_speed: float = velocity.dot(outward)
	var sideways_speed: float = velocity.dot(tangent)

	var radial_acceleration: float = -sideways_speed * sideways_speed / maxf(radius, 32.0)
	radial_acceleration -= radius_stiffness * (radius - well.orbit_radius)
	radial_acceleration -= radial_damping * radial_speed
	
	var sideways_acceleration: float = speed_response * (well.orbit_speed - sideways_speed)
	return (outward * radial_acceleration + tangent * sideways_acceleration).limit_length(max_orbit_acceleration)

func _set_active_well(well: GravityWell) -> void:
	active_well = well
	_challenger = null
	_challenge_time = 0.0
	if active_well != null:
		var outward: Vector2 = active_well.global_position.direction_to(global_position)
		var tangent := Vector2(-outward.y, outward.x)
		orbit_direction = -1.0 if velocity.dot(tangent) < 0.0 else 1.0

func _select_well(wells: Array[GravityWell], delta: float) -> void:
	if not is_instance_valid(active_well) or not wells.has(active_well):
		active_well = null
	elif active_well.influence_at(global_position) < 0.002:
		active_well = null


	var best: GravityWell
	var best_score: float = 0.004
	for well in wells:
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
