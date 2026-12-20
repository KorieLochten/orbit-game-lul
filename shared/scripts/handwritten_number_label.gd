@tool
class_name HandwrittenNumberLabel
extends Node2D

const DIGITS = [
	preload("res://shared/art/handwritten_digits/0.png"),
	preload("res://shared/art/handwritten_digits/1.png"),
	preload("res://shared/art/handwritten_digits/2.png"),
	preload("res://shared/art/handwritten_digits/3.png"),
	preload("res://shared/art/handwritten_digits/4.png"),
	preload("res://shared/art/handwritten_digits/5.png"),
	preload("res://shared/art/handwritten_digits/6.png"),
	preload("res://shared/art/handwritten_digits/7.png"),
	preload("res://shared/art/handwritten_digits/8.png"),
	preload("res://shared/art/handwritten_digits/9.png"),
]
const METERS_GLYPH: Texture2D = preload("res://shared/art/handwritten_digits/m.png")
const INK_SHADER: Shader = preload("res://shared/art/handwritten_digits/digit_ink.gdshader")
const GLYPH_SIZE := 48.0
const DIGIT_ADVANCE := 34.0
const DOT_ADVANCE := 14.0

var _text: String = ""
var _color: Color = Color.WHITE
var _width: float = 0.0
var _dots: Array[float] = []
var _material: ShaderMaterial
var _glyphs: Array[Sprite2D] = []

func configure(number_text: String, ink_color: Color) -> void:
	_text = number_text
	_color = ink_color
	if not is_instance_valid(_material):
		_material = ShaderMaterial.new()
		_material.shader = INK_SHADER
	_material.set_shader_parameter("ink_color", _color)
	_layout_glyphs()
	queue_redraw()

func get_text_width() -> float:
	return _width

func _layout_glyphs() -> void:
	_dots.clear()
	var cursor := 0.0
	var glyph_count := 0
	for character in _text:
		if character == ".":
			_dots.append(cursor + DOT_ADVANCE * 0.5)
			cursor += DOT_ADVANCE
		elif character.is_valid_int() or character == "m":
			var glyph := _get_glyph(glyph_count)
			glyph.texture = METERS_GLYPH if character == "m" else DIGITS[character.to_int()]
			glyph.position = Vector2(cursor + GLYPH_SIZE * 0.5, 0.0)
			glyph.scale = Vector2.ONE * (GLYPH_SIZE / 32.0)
			glyph.visible = true
			glyph_count += 1
			cursor += DIGIT_ADVANCE
	for index in range(glyph_count, _glyphs.size()):
		_glyphs[index].visible = false
	_width = cursor + GLYPH_SIZE - DIGIT_ADVANCE if glyph_count > 0 else cursor

func _get_glyph(index: int) -> Sprite2D:
	while _glyphs.size() <= index:
		var glyph := Sprite2D.new()
		glyph.name = "Digit%d" % _glyphs.size()
		glyph.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glyph.material = _material
		add_child(glyph, false, Node.INTERNAL_MODE_BACK)
		_glyphs.append(glyph)
	return _glyphs[index]

func _draw() -> void:
	for dot_x in _dots:
		draw_circle(Vector2(dot_x, 14.0), 4.0, _color)
