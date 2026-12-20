@tool
class_name AttractionFieldVisual
extends Node2D

const FIELD_SHADER: Shader = preload("res://gravity_well/attraction_field.gdshader")

var _path_band: Line2D
var _radial_disc: ColorRect
var _path_material: ShaderMaterial
var _radial_material: ShaderMaterial

func configure(path: OrbitPath, reach: float, tint: Color, opacity: float, show_field: bool) -> void:
	_ensure_nodes()
	visible = show_field
	if not show_field:
		return

	var color := Color(tint.r, tint.g, tint.b, opacity)
	_path_material.set_shader_parameter("field_color", color)
	_radial_material.set_shader_parameter("field_color", color)

	if is_instance_valid(path) and path.curve != null and path.curve.get_baked_length() > 0.0:
		var points: PackedVector2Array = path.transform * path.curve.get_baked_points()
		if points.size() > 1 and points[0].is_equal_approx(points[points.size() - 1]):
			points.remove_at(points.size() - 1)
		_path_band.points = points
		_path_band.width = reach * 2.0
		_path_band.visible = points.size() >= 3
		_radial_disc.visible = false
	else:
		_path_band.visible = false
		_radial_disc.position = Vector2(-reach, -reach)
		_radial_disc.size = Vector2.ONE * reach * 2.0
		_radial_disc.visible = true

func _ensure_nodes() -> void:
	if is_instance_valid(_path_band):
		return
	z_index = -10
	_path_material = ShaderMaterial.new()
	_path_material.shader = FIELD_SHADER
	_path_material.set_shader_parameter("radial", false)
	_radial_material = ShaderMaterial.new()
	_radial_material.shader = FIELD_SHADER
	_radial_material.set_shader_parameter("radial", true)

	_path_band = Line2D.new()
	_path_band.name = "PathBand"
	_path_band.closed = true
	_path_band.width = 1.0
	_path_band.joint_mode = Line2D.LINE_JOINT_ROUND
	_path_band.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_path_band.material = _path_material
	add_child(_path_band, false, Node.INTERNAL_MODE_BACK)

	_radial_disc = ColorRect.new()
	_radial_disc.name = "RadialDisc"
	_radial_disc.color = Color.WHITE
	_radial_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radial_disc.material = _radial_material
	add_child(_radial_disc, false, Node.INTERNAL_MODE_BACK)
