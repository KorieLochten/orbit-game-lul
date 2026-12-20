@tool
class_name BoostVisual
extends Node2D

const ARROW_TEXTURE: Texture2D = preload("res://gravity_well/art/boost_arrow.png")
const ARROW_SHADER: Shader = preload("res://gravity_well/art/boost_arrow.gdshader")
const ARROW_VISUAL_OFFSET := Vector2(-2.0, -45.0)

var direction: Vector2 = Vector2.ZERO
var multiplier: float = 1.0
var _indicator_color: Color = Color.WHITE
var _arrow_material: ShaderMaterial
var _arrows: Array[Sprite2D] = []
var _number_label: HandwrittenNumberLabel
var _label_left: float = 0.0
var _label_center_y: float = 0.0

func configure(new_direction: Vector2, new_multiplier: float, show_indicator: bool, indicator_color: Color) -> void:
	_ensure_arrows()
	direction = new_direction
	multiplier = new_multiplier
	_indicator_color = indicator_color
	visible = show_indicator
	z_index = 20
	_arrow_material.set_shader_parameter("arrow_color", _indicator_color)

	if direction.is_zero_approx():
		var directions := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
		for index in _arrows.size():
			_set_arrow(_arrows[index], directions[index], directions[index] * 100.0, 58.0)
	else:
		_set_arrow(_arrows[0], direction.normalized(), Vector2.ZERO, 106.0)
		for index in range(1, _arrows.size()):
			_arrows[index].visible = false
	_number_label.configure(_format_multiplier(), _indicator_color)
	var label_width: float = 28.0 + _number_label.get_text_width()
	var label_center := Vector2.ZERO if direction.is_zero_approx() else Vector2(0.0, 80.0)
	_label_left = label_center.x - label_width * 0.5
	_label_center_y = label_center.y
	_number_label.position = Vector2(_label_left + 28.0, _label_center_y)
	queue_redraw()

func _format_multiplier() -> String:
	if is_equal_approx(multiplier, roundf(multiplier)):
		return str(int(roundf(multiplier)))
	return str(snappedf(multiplier, 0.01))

func _ensure_arrows() -> void:
	if not _arrows.is_empty():
		return
	_arrow_material = ShaderMaterial.new()
	_arrow_material.shader = ARROW_SHADER
	for index in 4:
		var arrow := Sprite2D.new()
		arrow.name = "Arrow%d" % index
		arrow.texture = ARROW_TEXTURE
		arrow.offset = ARROW_VISUAL_OFFSET
		arrow.material = _arrow_material
		add_child(arrow, false, Node.INTERNAL_MODE_BACK)
		_arrows.append(arrow)
	_number_label = HandwrittenNumberLabel.new()
	_number_label.name = "NumberLabel"
	add_child(_number_label, false, Node.INTERNAL_MODE_BACK)

func _set_arrow(arrow: Sprite2D, forward: Vector2, center: Vector2, size: float) -> void:
	arrow.visible = true
	arrow.position = center
	arrow.rotation = Vector2.UP.angle_to(forward)
	arrow.scale = Vector2.ONE * (size / float(ARROW_TEXTURE.get_height()))

func _draw() -> void:
	var x_center := Vector2(_label_left + 12.0, _label_center_y)
	draw_line(x_center + Vector2(-8.0, -9.0), x_center + Vector2(8.0, 9.0), _indicator_color, 4.0, true)
	draw_line(x_center + Vector2(8.0, -9.0), x_center + Vector2(-8.0, 9.0), _indicator_color, 4.0, true)
