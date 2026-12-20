@tool
class_name OrbitalBody
extends CharacterBody2D

@export_flags("Player:1", "Moon:2", "Planet:4", "Star:8")
var gravity_layer: int = GravityTypes.Layer.PLANET

@export_range(0.0, 1000.0, 1.0, "or_greater") var mass_radius: float = 1.0:
	set(value):
		mass_radius = maxf(value, 0.0)
		queue_redraw()

@export_range(-1000.0, 1000.0, 1.0, "or_less", "or_greater") var orbit_path_offset: float = 1.0

@export var initial_velocity: Vector2 = Vector2.ZERO

@onready var well_controller: WellController = $WellController
@onready var orbit_controller: OrbitController = $OrbitController
@onready var facing_controller: FacingController = get_node_or_null("FacingController") as FacingController
@onready var gravity_well: GravityWell = get_node_or_null("GravityWell") as GravityWell

var current_direction: float = 1.0
var _world: OrbitWorld

func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		if get_parent() != null and get_tree().edited_scene_root != self:
			get_parent().set_editable_instance(self, true)
		return

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	velocity = initial_velocity
	well_controller.setup(self)
	well_controller.orbit_candidate_changed.connect(_on_orbit_candidate_changed)
	well_controller.well_entered.connect(_on_well_entered)
	orbit_controller.setup(self)
	if gravity_well != null:
		gravity_well.source_body = self
	add_to_group("orbital_bodies")

func setup(world: OrbitWorld) -> void:
	_world = world

func reset_for_level(spawn_transform: Transform2D) -> void:
	global_position = spawn_transform.origin
	global_rotation = spawn_transform.get_rotation()
	velocity = initial_velocity
	well_controller.reset()
	orbit_controller.reset()
	if facing_controller != null:
		facing_controller.reset()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var wells: Array[GravityWell] = []
	if is_instance_valid(_world):
		wells = _world.get_gravity_wells()
	well_controller.update(wells, delta, _hold_orbit_candidate())
	_update_orbit(delta)
	velocity += _calculate_acceleration(wells) * delta
	move_and_slide()
	_record_orbit_travel(orbit_controller.record_movement(current_direction))
	orbit_controller.update_orbit_state(delta)

	if facing_controller != null:
		var target_up := Vector2.ZERO
		var path_spin: float = 0.0
		var speed_multiplier: float = 1.0
		if _should_align_to_orbit():
			target_up = orbit_controller.get_facing_direction()
			path_spin = orbit_controller.get_facing_spin()
			speed_multiplier = orbit_controller.get_speed_multiplier()
		global_rotation = facing_controller.calculate_rotation(
			self, target_up, delta, path_spin, speed_multiplier
		)


func _calculate_acceleration(wells: Array[GravityWell]) -> Vector2:
	var well: GravityWell = orbit_controller.active_well
	if well == null or not well.has_orbit_path(orbit_path_offset):
		return well_controller.calculate_pull(wells, _ignored_pull_well())
	var selected_pull: Vector2 = well_controller.pull_from(well, orbit_controller.orbit_distance)
	var guidance: Vector2 = orbit_controller.calculate_guidance(velocity, well.get_source_velocity())
	if _uses_exclusive_orbit():
		return selected_pull.lerp(guidance, orbit_controller.orbit_guidance)
	var acceleration: Vector2 = well_controller.calculate_pull(wells, _ignored_pull_well(), well, orbit_controller.orbit_distance)
	if not wells.has(well):
		acceleration += selected_pull
	var blend: float = orbit_controller.orbit_guidance * well.orbit_influence_at(global_position, mass_radius, orbit_path_offset)
	return acceleration + (guidance - selected_pull) * blend

func _update_orbit(_delta: float) -> void:
	pass

func _on_orbit_candidate_changed(_previous_well: GravityWell, well: GravityWell) -> void:
	orbit_controller.set_well(well)

func _hold_orbit_candidate() -> bool:
	return false

func _uses_exclusive_orbit() -> bool:
	return false

func _ignored_pull_well() -> GravityWell:
	return null

func _should_align_to_orbit() -> bool:
	return orbit_controller.active_well != null

func _record_orbit_travel(_distance: float) -> void:
	pass

func _draw() -> void:
	if not Engine.is_editor_hint() or mass_radius <= 0.0:
		return
	draw_circle(Vector2.ZERO, mass_radius, Color(1.0, 0.65, 0.2, 0.08))
	draw_circle(Vector2.ZERO, mass_radius, Color(1.0, 0.65, 0.2, 0.8), false, 1.0, true)

func _on_well_entered(well: GravityWell) -> void:
	velocity = well.get_boosted_velocity(velocity)
