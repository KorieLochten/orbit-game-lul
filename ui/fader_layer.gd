extends CanvasLayer
signal fade_ended
signal fade_started


@onready var blocker: ColorRect = $Control/ColorRect



func do_fade_in():
	visible = true
	var tween = create_tween()
	tween.tween_callback(fade_started.emit)
	tween.tween_property(blocker, "color", Color(blocker.color, 1.0), 0.5)
	tween.tween_callback(fade_ended.emit)
	
	pass


func do_fade_out():
	visible = true
	
	var tween = create_tween()
	tween.tween_callback(fade_started.emit)
	tween.tween_property(blocker, "color", Color(blocker.color, 0.0), 0.5)
	tween.tween_callback(fade_ended.emit)
	pass

func reset_fader():
	visible = false
	blocker.color = Color(blocker.color, 1.0)
	pass
