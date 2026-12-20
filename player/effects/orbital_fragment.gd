class_name OrbitalFragment
extends OrbitalBody

var angular_velocity: float = 0.0
var _sprite: Sprite2D
var _seen_on_screen: bool = false
var _unseen_time: float = 0.0

func set_visual(sprite: Sprite2D) -> void:
	_sprite = sprite

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	global_rotation += angular_velocity * delta
	if not is_instance_valid(_sprite):
		queue_free()
		return
	if _is_sprite_on_screen():
		_seen_on_screen = true
	else:
		_unseen_time += delta
		if _seen_on_screen or _unseen_time >= 1.0:
			queue_free()

func _is_sprite_on_screen() -> bool:
	var sprite_rect := _sprite.get_rect()
	var sprite_transform := _sprite.get_global_transform_with_canvas()
	var top_left: Vector2 = sprite_transform * sprite_rect.position
	var top_right: Vector2 = sprite_transform * Vector2(sprite_rect.end.x, sprite_rect.position.y)
	var bottom_left: Vector2 = sprite_transform * Vector2(sprite_rect.position.x, sprite_rect.end.y)
	var bottom_right: Vector2 = sprite_transform * sprite_rect.end
	var bounds := Rect2(top_left, Vector2.ZERO)
	bounds = bounds.expand(top_right).expand(bottom_left).expand(bottom_right)
	return bounds.intersects(get_viewport().get_visible_rect(), true)
