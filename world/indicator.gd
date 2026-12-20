class_name WellIndicator
extends Node2D

const FLAG_TEXTURE: Texture2D = preload("res://world/art/flag.png")
const ARROW_TEXTURE: Texture2D = preload("res://gravity_well/art/boost_arrow.png")
const ARROW_SHADER: Shader = preload("res://gravity_well/art/boost_arrow.gdshader")

enum ScreenEdge { NONE, LEFT, RIGHT, TOP, BOTTOM }

var target: GravityWell
var player: Player
var is_objective: bool = false
var edge_margin: float = 72.0
var pixels_per_meter: float = 100.0
var screen_edge: ScreenEdge = ScreenEdge.NONE

var _icon: Sprite2D
var _distance_label: HandwrittenNumberLabel
var _last_distance: int = -1

func configure(well: GravityWell, tracked_player: Player, objective: bool, margin: float, unit_size: float) -> void:
	target = well
	player = tracked_player
	is_objective = objective
	edge_margin = margin
	pixels_per_meter = maxf(unit_size, 1.0)
	_icon = Sprite2D.new()
	_icon.texture = FLAG_TEXTURE if is_objective else ARROW_TEXTURE
	_icon.scale = Vector2.ONE * ((80.0 if is_objective else 54.0) / float(_icon.texture.get_height()))
	if not is_objective:
		var material := ShaderMaterial.new()
		material.shader = ARROW_SHADER
		material.set_shader_parameter("arrow_color", target.tint)
		_icon.material = material
	add_child(_icon)
	_distance_label = HandwrittenNumberLabel.new()
	_distance_label.scale = Vector2.ONE * 0.45
	add_child(_distance_label)
	_update_distance()

func update_display(canvas_transform: Transform2D, viewport_size: Vector2) -> void:
	if not is_instance_valid(target) or not is_instance_valid(player) or player.is_dead:
		screen_edge = ScreenEdge.NONE
		hide()
		return
	var center: Vector2 = viewport_size * 0.5
	var direction: Vector2 = canvas_transform * target.global_position - center
	var half_size: Vector2 = center - Vector2.ONE * edge_margin
	var fraction_x: float = half_size.x / maxf(absf(direction.x), 0.001)
	var fraction_y: float = half_size.y / maxf(absf(direction.y), 0.001)
	var fraction: float = minf(1.0, minf(fraction_x, fraction_y))
	var offscreen: bool = fraction < 1.0
	screen_edge = ScreenEdge.NONE
	if offscreen:
		if fraction_x < fraction_y:
			screen_edge = ScreenEdge.LEFT if direction.x < 0.0 else ScreenEdge.RIGHT
		else:
			screen_edge = ScreenEdge.TOP if direction.y < 0.0 else ScreenEdge.BOTTOM
	show()
	position = center + direction * fraction
	if is_objective and not offscreen:
		position.y -= 42.0
	if not is_objective:
		if offscreen:
			if not direction.is_zero_approx():
				_icon.rotation = Vector2.UP.angle_to(direction)
		else:
			position.y = maxf(position.y - 62.0, edge_margin)
			_icon.rotation = PI
	_update_distance()
	_distance_label.position.y = -42.0 if not is_objective and not offscreen else 40.0

func _update_distance() -> void:
	var current_well: GravityWell = player.orbit_controller.orbit_well
	var origin: Vector2 = current_well.global_position if is_instance_valid(current_well) else player.global_position
	var distance: float = origin.distance_to(target.global_position)
	var units: int = ceili(distance / pixels_per_meter)
	if units == _last_distance:
		return
	_last_distance = units
	var color: Color = Color(1.0, 0.3, 0.3) if is_objective else target.tint
	_distance_label.configure("%dm" % units, color)
	_distance_label.position = Vector2(-_distance_label.get_text_width() * _distance_label.scale.x * 0.5, 40.0)
