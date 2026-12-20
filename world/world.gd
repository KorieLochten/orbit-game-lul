class_name OrbitWorld
extends Node2D

const FRAGMENT_SCENE: PackedScene = preload("res://player/effects/orbital_fragment.tscn")

@export_group("Death")

@export_range(0.1, 5.0, 0.1) var respawn_delay: float = 1.0

@export_range(0.0, 1000.0, 10.0, "or_greater") var fragment_burst_speed: float = 220.0

@export_range(0.0, 20.0, 0.1, "or_greater") var fragment_spin_speed: float = 3.0

@onready var _player: Player = $Player
@onready var _level: Node2D = $Level
@onready var _camera_controller: CameraController = $CameraController
@onready var _death_overlay: ColorRect = $DeathFeedback/Overlay
@onready var _death_label: Label = $DeathFeedback/Overlay/Label
@onready var _fragments: Node2D = $Fragments

var cached_wells = null
var _player_spawner: PlayerSpawner

func _ready() -> void:
	_setup_orbital_bodies()
	var flight: FlightController = _player.flight_controller

	flight.flight_state_updated.connect(
		_camera_controller.on_flight_state_updated
	)
	_player.orbit_controller.orbit_changed.connect(
		_camera_controller.on_orbit_changed
	)

	_camera_controller.on_flight_state_updated(flight.flight_state)
	_camera_controller.setup(_player)
	_player.died.connect(_on_player_died)
	var spawners: Array[PlayerSpawner] = _get_player_spawners(_level)
	assert(spawners.size() == 1, "A level needs exactly one PlayerSpawner.")
	_player_spawner = spawners[0]
	_player_spawner.spawn(_player)

func get_player() -> Player:
	return _player

func get_current_level() -> Node2D:
	return _level

func get_gravity_wells() -> Array[GravityWell]:
	if cached_wells != null:
		return cached_wells
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well) and not well.is_queued_for_deletion() and _level.is_ancestor_of(well):
			wells.append(well)
	cached_wells = wells
	return wells

func _get_player_spawners(level: Node2D) -> Array[PlayerSpawner]:
	var spawners: Array[PlayerSpawner] = []
	for node in level.find_children("*", "", true, false):
		if node is PlayerSpawner:
			spawners.append(node)
	return spawners

func _on_player_died(cause: StringName, impact_velocity: Vector2) -> void:
	_spawn_fragments(impact_velocity)
	_death_label.text = "DESTROYED\n%s" % cause
	_death_overlay.show()
	_camera_controller.shake(18.0)
	await get_tree().create_timer(respawn_delay).timeout
	if not is_instance_valid(_player) or not is_instance_valid(_player_spawner):
		return
	_player_spawner.spawn(_player)
	_death_overlay.hide()

func _spawn_fragments(impact_velocity: Vector2) -> void:
	var visual := _player.visual_controller
	var count := visual.sprite_segments.size()
	for index in count:
		var source: Sprite2D = visual.sprite_segments[index]
		if not is_instance_valid(source) or source.texture == null:
			continue
		var center: Vector2 = source.to_global(source.get_rect().get_center())
		var outward: Vector2 = center - _player.global_position
		if outward.is_zero_approx():
			outward = Vector2.from_angle(_player.global_rotation + TAU * float(index) / float(count))
		else:
			outward = outward.normalized()
		outward = outward.rotated(randf_range(-0.25, 0.25))

		var fragment := FRAGMENT_SCENE.instantiate() as OrbitalFragment
		fragment.initial_velocity = impact_velocity + outward * fragment_burst_speed
		fragment.gravity_layer = _player.gravity_layer
		fragment.orbit_path_offset = _player.orbit_path_offset
		fragment.angular_velocity = randf_range(-fragment_spin_speed, fragment_spin_speed)
		_fragments.add_child(fragment)
		fragment.global_position = center
		fragment.setup(self)

		var image := source.duplicate() as Sprite2D
		fragment.add_child(image)
		image.global_transform = source.global_transform
		image.use_parent_material = false
		image.material = source.material if source.material != null else visual.material
		fragment.set_visual(image)

func _setup_orbital_bodies() -> void:
	for node in get_tree().get_nodes_in_group("orbital_bodies"):
		var body := node as OrbitalBody
		
		if body == null or body.is_queued_for_deletion():
			continue
			
		if body == _player or _level.is_ancestor_of(body):
			body.setup(self)
