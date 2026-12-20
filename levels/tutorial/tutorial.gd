extends Node2D

const INTRO_SOUND: AudioStream = preload("res://shared/audio/intro.wav")
const GAME_SCENE: PackedScene = preload("res://world/world.tscn")

@onready var _ship: Node2D = $Ship
@onready var _earth: Node2D = $Earth
@onready var _sun: Node2D = $Sun
@onready var _neptune: Node2D = $Sun/Neptune
@onready var _earth_anchor: RemoteTransform2D = $Earth/OrbitAnchor
@onready var _neptune_anchor: RemoteTransform2D = $Sun/Neptune/OrbitAnchor
@onready var _caption: Label = $Captions/Label
@onready var _door: Polygon2D = $Background/Door

var _earth_spin: float = 0.7
var _sun_spin: float = 0.2
var _neptune_spin: float = 0.8

func _ready() -> void:
	Sound.play_sfx(INTRO_SOUND, -6.0)
	_run_tutorial()

func _process(delta: float) -> void:
	_earth.rotation += _earth_spin * delta
	_sun.rotation += _sun_spin * delta
	_neptune.rotation += _neptune_spin * delta

func _run_tutorial() -> void:
	await _say("Before you begin your journey,\nyou must undergo some training", 3.0)
	await _say("Welcome to our hyperrealistic space simulator", 2.0)
	await _say("Ready...", 0.9)
	_caption.text = "Ready... Go!"
	await _fly_to(_earth_anchor.global_position, 0.7)
	_attach(_earth_anchor)
	_earth_spin = 1.3

	await _say("Nice work!", 1.5)
	await _say("Stay in orbit before launching to the next planet", 2.5)
	_earth_spin = 2.4
	await _wait(1.5)
	_caption.text = "???"
	_detach(_earth_anchor)
	await _fly_to(_neptune_anchor.global_position, 1.1)
	_attach(_neptune_anchor)
	_neptune_spin = 2.0

	await _say("Close enough, I guess that works", 1.5)
	await _say("Now make it onto the launch platform", 2.5)
	_detach(_neptune_anchor)
	await _fly_to(Vector2(1050, 70), 0.35)
	_caption.text = "..."
	await _fly_to(Vector2(1110, 510), 0.4)
	await _say("You're a natural! Or something...", 2.0)
	await _say("Sounds like you are ready to go", 1.5)

	var door_tween := create_tween()
	door_tween.tween_property(_door, "position:y", _door.position.y - 130.0, 0.4)
	await door_tween.finished
	_caption.text = "Off you go!"
	await _fly_to(Vector2(1450, 380), 1.2)
	get_tree().change_scene_to_packed(GAME_SCENE)

func _say(message: String, seconds: float) -> void:
	_caption.text = message
	await _wait(seconds)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _fly_to(destination: Vector2, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_ship, "global_position", destination, seconds)
	await tween.finished

func _attach(anchor: RemoteTransform2D) -> void:
	anchor.remote_path = anchor.get_path_to(_ship)

func _detach(anchor: RemoteTransform2D) -> void:
	anchor.remote_path = NodePath()
