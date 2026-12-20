@tool
class_name OrbitPathSettings
extends Resource

enum Shape {
	CIRCLE,
	RECTANGLE,
	TRIANGLE,
	ELLIPSE,
	POLYGON,
	LISSAJOUS,
}

@export var shape: Shape = Shape.CIRCLE:
	set(value):
		shape = value
		notify_property_list_changed()
		emit_changed()

@export var radius: float = 120.0:
	set(value):
		radius = maxf(value, 1.0)
		emit_changed()

@export var rectangle_size: Vector2 = Vector2(240.0, 160.0):
	set(value):
		rectangle_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		emit_changed()

@export var triangle_size: Vector2 = Vector2(240.0, 200.0):
	set(value):
		triangle_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		emit_changed()

@export var ellipse_size: Vector2 = Vector2(280.0, 160.0):
	set(value):
		ellipse_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		emit_changed()

@export_range(3, 32, 1) var polygon_sides: int = 6:
	set(value):
		polygon_sides = clampi(value, 3, 32)
		emit_changed()

@export var lissajous_radii: Vector2 = Vector2(160.0, 80.0):
	set(value):
		lissajous_radii = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		emit_changed()

func _validate_property(property: Dictionary) -> void:
	match property["name"]:
		"radius":
			if shape not in [Shape.CIRCLE, Shape.POLYGON]:
				property["usage"] &= ~PROPERTY_USAGE_EDITOR
		"rectangle_size":
			if shape != Shape.RECTANGLE:
				property["usage"] &= ~PROPERTY_USAGE_EDITOR
		"triangle_size":
			if shape != Shape.TRIANGLE:
				property["usage"] &= ~PROPERTY_USAGE_EDITOR
		"ellipse_size":
			if shape != Shape.ELLIPSE:
				property["usage"] &= ~PROPERTY_USAGE_EDITOR
		"polygon_sides":
			if shape != Shape.POLYGON:
				property["usage"] &= ~PROPERTY_USAGE_EDITOR
		"lissajous_radii":
			if shape != Shape.LISSAJOUS:
				property["usage"] &= ~PROPERTY_USAGE_EDITOR
