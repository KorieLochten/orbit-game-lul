extends Node2D

const INTRO_SOUND: AudioStream = preload("res://shared/audio/intro.wav")
const LAUNCH_SOUND: AudioStream = preload("res://shared/audio/launch.wav")
const GAME_SCENE: PackedScene = preload("res://world/world.tscn")

@onready var _ship: Node2D = $VisualController
@onready var _earth: Node2D = $earth
@onready var _sun: Node2D = $sun
@onready var _neptune: Node2D = $sun/neptune
@onready var _earth_anchor: RemoteTransform2D = $earth/RemoteTransform2D
@onready var _neptune_anchor: RemoteTransform2D = $sun/neptune/RemoteTransform2D
@onready var _door: Polygon2D = $Background/door

var _earth_speed: float = 2.0
var _sun_speed: float = 2.0
var _neptune_speed: float = 2.0

func _ready() -> void:
	Sound.play_sfx(INTRO_SOUND, -6.0)
	_run_tutorial()

func _process(delta: float) -> void:
	_earth.rotation += _earth_speed * delta
	_sun.rotation += _sun_speed * delta
	_neptune.rotation += _neptune_speed * delta

func _run_tutorial() -> void:
	await _wait(2.0)

	await _fly_to_anchor(_earth_anchor, 0.3)
	_attach(_earth_anchor)
	_earth_speed += 2.0
	for duration in [1.0, 0.5, 0.5, 0.75]:
		_earth_speed += 2.0
		await _wait(duration)

	_detach(_earth_anchor)
	await _fly_to_anchor(_neptune_anchor, 0.25)
	_attach(_neptune_anchor)
	await _say("Close enough, I guess that works", 0.5)
	_neptune_speed += 2.0
	_earth_speed -= 2.0
	await _say("Now make it onto the launch platform", 0.5)
	_neptune_speed += 2.0
	_sun_speed += 2.0
	_earth_speed -= 2.0
	await _wait(0.5)
	_sun_speed += 2.0
	_neptune_speed += 2.0
	_earth_speed -= 2.0
	await _say("Any day now", 0.5)
	_neptune_speed += 2.0
	_earth_speed -= 2.0

	_detach(_neptune_anchor)
	await _fly_to(Vector2(1010, 35.7), 0.3)
	await _fly_to(Vector2(1129, 340), 0.3)
	await _say("You're a natural! Or something...", 0.5)
	await _say("Sounds like you are ready to go", 0.25)

	var door_tween := create_tween()
	door_tween.tween_property(_door, "global_position", _door.global_position + Vector2(0, -125), 0.3)
	await door_tween.finished
	await _wait(0.7)
	Sound.play_sfx(LAUNCH_SOUND, -12.0)
	await _fly_to(_ship.global_position + Vector2(400, 0), 2.0)
	get_tree().change_scene_to_packed(GAME_SCENE)

func _say(message: String, seconds: float) -> void:
	#used to use a message, now we don't
	await _wait(seconds)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _fly_to(destination: Vector2, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_ship, "global_position", destination, seconds)
	await tween.finished

func _fly_to_anchor(anchor: RemoteTransform2D, seconds: float) -> void:
	var start: Vector2 = _ship.global_position
	var elapsed: float = 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_ship.global_position = start.lerp(anchor.global_position, clampf(elapsed / seconds, 0.0, 1.0))
	_ship.global_position = anchor.global_position

func _attach(anchor: RemoteTransform2D) -> void:
	anchor.remote_path = anchor.get_path_to(_ship)
	anchor.update_position = true
	anchor.update_rotation = true
	anchor.update_scale = false

func _detach(anchor: RemoteTransform2D) -> void:
	anchor.remote_path = NodePath()
