class_name OrbitWorld
extends Node2D

const FRAGMENT_SCENE: PackedScene = preload("res://player/effects/orbital_fragment.tscn")
const EXPLOSION_SFX: AudioStream = preload("res://shared/audio/explosion.wav")
const MUSIC_TRACK: AudioStream = preload("res://shared/audio/horrible_song_man.wav")

signal level_sequence_finished(level: OrbitLevel)

@export var current_level: PackedScene

@export_group("Orbit preview")
@export_range(100.0, 10000.0, 100.0, "or_greater") var nearby_well_range: float = 4000.0

@export_group("Death")

@export_range(0.1, 5.0, 0.1) var respawn_delay: float = 1.0

@export_range(0.0, 1000.0, 10.0, "or_greater") var fragment_burst_speed: float = 220.0

@export_range(0.0, 20.0, 0.1, "or_greater") var fragment_spin_speed: float = 3.0
@export_range(1, 10, 1) var max_death_bodies: int = 3

@export_group("Audio")
@export_range(-40.0, 0.0, 1.0) var music_volume_db: float = -6.0

@onready var _player: Player = $Player
@onready var _levels: Node2D = $Levels
@onready var _camera_controller: CameraController = $CameraController
@onready var _indicator_manager: IndicatorManager = $Indicators
@onready var _death_overlay: ColorRect = $DeathFeedback/Overlay
@onready var _victory_overlay: ColorRect = $Victory/ColorRect
@onready var _death_label: Label = $DeathFeedback/Overlay/Label
@onready var _fragments: Node2D = $Fragments

var cached_wells = null
var _sequence_finished: bool = false

var _current_level: OrbitLevel
var _previous_level: OrbitLevel

func _ready() -> void:
	var level = current_level.instantiate() as OrbitLevel
	_setup_level(level)
	_setup_orbital_bodies(_current_level)
	var flight: FlightController = _player.flight_controller

	flight.flight_state_updated.connect(
		_camera_controller.on_flight_state_updated
	)
	_player.orbit_controller.orbit_changed.connect(
		_camera_controller.on_orbit_changed
	)
	_player.orbit_controller.orbit_changed.connect(_on_orbit_changed)

	_camera_controller.on_flight_state_updated(flight.flight_state)
	_camera_controller.setup(_player, self)
	level.setup(_player)
	_player.died.connect(_on_player_died)
	_indicator_manager.setup(self, _player)
	Sound.play_music(MUSIC_TRACK, music_volume_db)

func _exit_tree() -> void:
	if is_instance_valid(Sound):
		Sound.stop_music()

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.is_action_pressed("reset") and not key.echo:
		_player.die()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	for death_body in _fragments.get_children():
		if death_body.get_child_count() == 0:
			death_body.queue_free()

func get_player() -> Player:
	return _player

func get_current_level() -> OrbitLevel:
	return _current_level

func _setup_level(next_level: OrbitLevel, position: Vector2 = Vector2.ZERO):
	var previous_level
	if not _current_level:
		_current_level = next_level
	else:
		previous_level = current_level
		if _current_level.last_level:
			_victory_overlay.show()
			return
		
	if _previous_level and previous_level:
		previous_level.queue_free()
		previous_level = _previous_level
		
	_levels.add_child(next_level)
	next_level.place_after(position)
	cached_wells = null
	_setup_orbital_bodies(next_level)
	_current_level = next_level

func get_gravity_wells() -> Array[GravityWell]:
	if cached_wells != null:
		return cached_wells
	var wells: Array[GravityWell] = []
	for level in _levels.get_children():
		if level is OrbitLevel:
			wells.append_array(level.get_gravity_wells())
	cached_wells = wells
	return wells

func get_nearby_wells(body: Player, current_well: GravityWell, max_distance: float) -> Array[GravityWell]:
	var nearby: Array[GravityWell] = []
	for well in get_gravity_wells():
		if well == current_well or not is_instance_valid(well):
			continue
		if not body.well_controller.can_affect_body(well):
			continue
		if current_well.global_position.distance_to(well.global_position) <= max_distance:
			nearby.append(well)
	return nearby

func _on_orbit_changed(_previous_well: GravityWell, well: GravityWell) -> void:
	if _sequence_finished or not is_instance_valid(well) or not well.end_orbit:
		return
	if not _current_level.is_ancestor_of(well):
		return
	if _current_level.next_level_scene == null:
		_sequence_finished = true
		level_sequence_finished.emit(_current_level)
		return
	var next_level := _current_level.next_level_scene.instantiate() as OrbitLevel
	if next_level == null:
		push_error("The next level scene must have an OrbitLevel root.")
		return
	
	_setup_level(next_level, well.global_position)

func _on_player_died(impact_velocity: Vector2, cause: int) -> void:
	_spawn_fragments(impact_velocity, cause)
	Sound.play_sfx(EXPLOSION_SFX)
	_death_label.text = "DESTROYED"
	_death_overlay.show()
	_camera_controller.shake(18.0)
	await get_tree().create_timer(respawn_delay).timeout
	if not is_instance_valid(_player):
		return
	
	_current_level.setup(_player)
	_death_overlay.hide()

func _spawn_fragments(impact_velocity: Vector2, cause: int) -> void:
	while _fragments.get_child_count() >= max_death_bodies:
		var oldest: Node = _fragments.get_child(0)
		_fragments.remove_child(oldest)
		oldest.queue_free()
	var death_body := Node2D.new()
	death_body.name = "DeathBody"
	_fragments.add_child(death_body)
	var visual := _player.visual_controller
	var count := visual.sprite_segments.size()
	for index in count:
		var source: Sprite2D = visual.sprite_segments[index]
		if not is_instance_valid(source) or source.texture == null:
			continue
		var center: Vector2 = source.to_global(source.get_rect().get_center())

		var fragment := FRAGMENT_SCENE.instantiate() as OrbitalFragment
		if cause == Player.DeathCause.FREE_FLIGHT_TIMEOUT:
			fragment.initial_velocity = Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(fragment_burst_speed * 0.5, fragment_burst_speed * 1.5)
		else:
			var outward: Vector2 = center - _player.global_position
			if outward.is_zero_approx():
				outward = Vector2.from_angle(_player.global_rotation + TAU * float(index) / float(count))
			else:
				outward = outward.normalized()
			outward = outward.rotated(randf_range(-0.25, 0.25))
			fragment.initial_velocity = impact_velocity + outward * fragment_burst_speed
		fragment.gravity_layer = _player.gravity_layer
		fragment.orbit_path_offset = _player.orbit_path_offset
		fragment.angular_velocity = randf_range(-fragment_spin_speed, fragment_spin_speed)
		death_body.add_child(fragment)
		fragment.global_position = center
		fragment.setup(self)

		var image := source.duplicate() as Sprite2D
		fragment.add_child(image)
		image.global_transform = source.global_transform
		image.use_parent_material = false
		image.material = source.material if source.material != null else visual.material
		fragment.set_visual(image)

func _setup_orbital_bodies(level: OrbitLevel) -> void:
	for node in get_tree().get_nodes_in_group("orbital_bodies"):
		var body := node as OrbitalBody
		
		if body == null or body.is_queued_for_deletion():
			continue
			
		if body == _player or level.is_ancestor_of(body):
			body.setup(self)
