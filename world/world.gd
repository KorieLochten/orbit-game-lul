class_name OrbitWorld
extends Node2D

var _level: Node2D

@export var levels: Array[PackedScene]
var _current_level: int = 0


@onready var _player: Player = $Player
@onready var _camera_controller: CameraController = $CameraController
@onready var _fader = $FaderLayer

var cached_wells = null
var level: OrbitLevel


func _ready() -> void:
	var flight: FlightController = _player.flight_controller

	flight.flight_state_updated.connect(
		_camera_controller.on_flight_state_updated
	)
	flight.orbit_changed.connect(
		_camera_controller.on_orbit_changed
	)
	

	_camera_controller.on_flight_state_updated(flight.flight_state)
	_camera_controller.setup(_player)
	
	
	_player.flight_controller.orbit_changed.connect(_on_well_changed)
	

	change_current_level(levels[_current_level])
	
	pass

func start_level():
	pass

func get_player() -> Player:
	return _player

func get_current_level() -> Node2D:
	return _level

func change_current_level(new_level_tscn: PackedScene) -> void:
	_fader.do_fade_in()
	await _fader.fade_ended
	
	if _level:
		_level.queue_free()
	
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	
	
	var new_level: OrbitLevel = new_level_tscn.instantiate()
	add_child(new_level)
	_level = new_level
	update_gravity_wells()
	_setup_orbital_bodies()

	var spawner: PlayerSpawner = new_level.get_player_spawn()
	spawner.spawn(_player)
	
	
	_fader.do_fade_out()
	await _fader.fade_ended
	
	await get_tree().create_timer(0.5).timeout
	
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	pass

func get_gravity_wells() -> Array[GravityWell]:
	if cached_wells == null:
		update_gravity_wells()
	return cached_wells

func update_gravity_wells():
	var wells: Array[GravityWell] = []
	for node in get_tree().get_nodes_in_group("gravity_wells"):
		var well := node as GravityWell
		if is_instance_valid(well) and not well.is_queued_for_deletion() and _level.is_ancestor_of(well):
			wells.append(well)
			
	cached_wells = wells
	pass


func _setup_orbital_bodies() -> void:
	for node in get_tree().get_nodes_in_group("orbital_bodies"):
		var body := node as OrbitalBody
		
		if body == null or body.is_queued_for_deletion():
			continue
			
		if body == _player or _level.is_ancestor_of(body):
			body.setup(self)
			
	


func _on_fader_layer_fade_started() -> void:
	print("started")
	pass # Replace with function body.

func _on_fader_layer_fade_ended() -> void:

	print("ended")
	pass # Replace with function body.


func _on_button_pressed() -> void:
	_current_level = (_current_level - 1) % len(levels) 
	change_current_level(levels[_current_level])
	pass # Replace with function body.


func _on_button_2_pressed() -> void:
	_current_level = (_current_level + 1) % len(levels) 
	change_current_level(levels[_current_level])
	pass # Replace with function body.

func _on_well_changed(_prev: GravityWell, cur: GravityWell):
	if cur and cur.end_orbit:
		_current_level = (_current_level + 1) % len(levels) 
		change_current_level(levels[_current_level])
	pass
