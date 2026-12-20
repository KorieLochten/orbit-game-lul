class_name OrbitWorld
extends Node2D

@onready var _player: Player = $Player
@onready var _level: Node2D = $Level
@onready var _camera_controller: CameraController = $CameraController

var cached_wells = null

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
	var spawners: Array[PlayerSpawner] = _get_player_spawners(_level)
	assert(spawners.size() == 1, "A level needs exactly one PlayerSpawner.")
	spawners[0].spawn(_player)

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
	
func _setup_orbital_bodies() -> void:
	for node in get_tree().get_nodes_in_group("orbital_bodies"):
		var body := node as OrbitalBody
		
		if body == null or body.is_queued_for_deletion():
			continue
			
		if body == _player or _level.is_ancestor_of(body):
			body.setup(self)
			
	
