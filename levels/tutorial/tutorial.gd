extends Node2D

@onready var player = $VisualController
@onready var magnet1 = $earth/RemoteTransform2D
@onready var magnet2 = $sun/neptune/RemoteTransform2D
@onready var label = $CanvasLayer/Label
@onready var door = $Background/door

#rotation speeds
var e_speed = 2
var s_speed = 2
var n_speed = 2

#We are just rigging all the timing so everything lines up
#Nothing actually works but that's ok

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	
	await wait(2.0)
	label.text = "Before you begin your journey,\nyou must undergo some training"
	await wait(4.0)
	label.text = "Welcome to our hyperrealistic space simulator"
	await wait(2.0)
	label.text = "Ready..."
	await wait(0.9)
	label.text = "Ready... Go!"
	
	
	#spring launcher to first magnet
	fly(Vector2(0, -700), 0.3)
	attach(magnet1)
	#Spin
	e_speed += 2
	
	await wait(1.0)
	label.text = "Nice work!"
	await wait(2.0)
	label.text = "Stay in orbit before launching to the next planet"
	e_speed += 2
	await wait(1.0)
	e_speed += 2
	await wait(0.5)
	e_speed += 2
	await wait(0.5)
	e_speed += 2
	await wait(0.75)
	label.text = "???"
	detach(magnet1)
	fly(Vector2(520, 220), 0.9)

	
	#launch to second magnet
	await wait(1.35)
	label.text = "close enough, I guess that works"
	attach(magnet2)
	#the speed going crazy here is ok
	await wait(1)
	n_speed +=2
	e_speed -= 2
	label.text = "Now make it onto the launch platform"
	await wait(1)
	n_speed +=2
	s_speed +=2
	e_speed -= 2
	await wait(1.8)
	s_speed +=2
	n_speed +=2
	e_speed -= 2
	label.text = "Any day now"
	await wait(1)
	n_speed +=2
	e_speed -= 2
	await wait(1)
	#crash into ceiling
	detach(magnet2)
	#fly(Vector2(300, -1000), 0.3)
	fly_to(Vector2(1010, 35.7), 0.3)
	#(1010.14, 35.72208)
	label.text = "..."
	#crash onto platform
	await wait(0.3)
	#fly(Vector2(350, 1000), 0.3)
	fly_to(Vector2(1129, 340), 0.3)
	#(1128.844, 339.8054)

	label.text = "You're a natural! or something..."
	e_speed -= 2
	s_speed -= 2
	n_speed -= 2
	await wait(2)
	label.text = "Sounds like you are ready to go"
	e_speed -= 2
	s_speed -= 2
	n_speed -= 2
	#eject
	var tween := create_tween()
	tween.tween_property(door, "global_position", door.global_position + Vector2(0, -125), 0.3)
	await wait(1)
	fly(Vector2(200, 0), 2)
	pass # Replace with function body.


#launches the player
func fly(velocity : Vector2, sec : float) -> void:
	var tween := create_tween()
	tween.tween_property(player, "global_position", player.global_position + velocity*sec, sec)
	pass

#ok... need this to really hack it.
#apparently it's non-deterministic when just using fly
func fly_to(pos : Vector2, sec : float) -> void:
	var tween := create_tween()
	tween.tween_property(player, "global_position", pos, sec)
	pass

func attach(magnet : RemoteTransform2D) -> void:
	magnet.update_position = true
	magnet.update_rotation = true
	magnet.remote_path = magnet.get_path_to(player)
	pass

func detach(magnet : RemoteTransform2D) -> void:
	magnet.remote_path = NodePath()
	pass

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	pass
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	$earth.rotation += e_speed * delta
	$sun.rotation += s_speed * delta
	$sun/neptune.rotation += n_speed * delta
	pass
