@tool
class_name GravityWell
extends Node2D


@export_flags("Player:1", "Moon:2", "Planet:4", "Star:8")
var affects_mask: int = (
	GravityTypes.Layer.PLAYER
	| GravityTypes.Layer.MOON
)

@onready var orbit_path: OrbitPath = get_node_or_null("OrbitPath") as OrbitPath

@export var end_orbit: bool = false;

var source_body: OrbitalBody

var _attraction_outlines: Array[PackedVector2Array] = []

enum OrbitShape {
	CIRCLE,
	RECTANGLE,
	TRIANGLE,
	ELLIPSE,
	POLYGON,
	LISSAJOUS
}

@export var orbit_shape: OrbitShape = OrbitShape.CIRCLE:
	set(value):
		orbit_shape = value
		notify_property_list_changed()
		_rebuild_orbit_path()


@export var attraction_range: float = 260.0:
	set(value):
		if value <= 0.0:
			return
		attraction_range = maxf(value, 1.0)
		_rebuild_attraction_outlines()


@export var orbit_radius: float = 120.0:
	set(value):
		orbit_radius = maxf(value, 1.0)
		_rebuild_orbit_path()

@export var rectangle_size: Vector2 = Vector2(240.0, 160.0):
	set(value):
		rectangle_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		_rebuild_orbit_path()


@export var triangle_size: Vector2 = Vector2(240.0, 200.0):
	set(value):
		if value.x <= 0.0 or value.y <= 0.0:
			return
		triangle_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		_rebuild_orbit_path()


@export var ellipse_size: Vector2 = Vector2(280.0, 160.0):
	set(value):
		if value.x <= 0.0 or value.y <= 0.0:
			return
		ellipse_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		_rebuild_orbit_path()


@export_range(3, 32, 1) var polygon_sides: int = 6:
	set(value):
		if value <= 0:
			return
		polygon_sides = clampi(value, 3, 32)
		_rebuild_orbit_path()

@export var base_orbit_speed: float = 150.0:
	set(value):
		if value > 0.0:
			base_orbit_speed = value
			

@export var pull_strength: float = 105.0

@export var tint: Color = Color(0.3, 0.7, 1.0):
	set(value):
		tint = value
		queue_redraw()

@export var scale_factor: float = 1.0:
	set(value):
		scale_factor = maxf(value, 0.01)
		_rebuild_orbit_path()

func _validate_property(property: Dictionary) -> void:
	if property["name"] == "orbit_radius" and orbit_shape not in [OrbitShape.CIRCLE, OrbitShape.POLYGON]:
		property["usage"] &= ~PROPERTY_USAGE_EDITOR
	elif property["name"] == "rectangle_size" and orbit_shape != OrbitShape.RECTANGLE:
		property["usage"] &= ~PROPERTY_USAGE_EDITOR
	elif property["name"] == "triangle_size" and orbit_shape != OrbitShape.TRIANGLE:
		property["usage"] &= ~PROPERTY_USAGE_EDITOR
	elif property["name"] == "ellipse_size" and orbit_shape != OrbitShape.ELLIPSE:
		property["usage"] &= ~PROPERTY_USAGE_EDITOR
	elif property["name"] == "polygon_sides" and orbit_shape != OrbitShape.POLYGON:
		property["usage"] &= ~PROPERTY_USAGE_EDITOR

func _ready() -> void:
	add_to_group("gravity_wells")
	_rebuild_orbit_path()

func _rebuild_orbit_path() -> void:
	queue_redraw()
	if not is_instance_valid(orbit_path):
		orbit_path = get_node_or_null("OrbitPath") as OrbitPath
	if not is_instance_valid(orbit_path):
		return

	match orbit_shape:
		OrbitShape.CIRCLE:
			orbit_path.rebuild_circle(get_scaled_orbit_radius())

		OrbitShape.RECTANGLE:
			orbit_path.rebuild_rectangle(rectangle_size * scale_factor)
		OrbitShape.TRIANGLE:
			orbit_path.rebuild_triangle(triangle_size * scale_factor)
		OrbitShape.ELLIPSE:
			orbit_path.rebuild_ellipse(ellipse_size * scale_factor)
		OrbitShape.LISSAJOUS:
			orbit_path.rebuild_lissajous(Vector2(160.0, 80.0) * scale_factor)
		OrbitShape.POLYGON:
			orbit_path.rebuild_regular_polygon(get_scaled_orbit_radius(), polygon_sides)
	_rebuild_attraction_outlines()

func get_source_velocity() -> Vector2:
	return source_body.velocity if is_instance_valid(source_body) else Vector2.ZERO

func get_scaled_attraction_range() -> float:
	return attraction_range * scale_factor

func get_scaled_orbit_radius() -> float:
	return orbit_radius * scale_factor

func has_orbit_path(path_offset: float = 0.0) -> bool:
	return is_instance_valid(orbit_path) and orbit_path.get_path_length(path_offset) > 0.0

func get_orbit_length(path_offset: float = 0.0) -> float:
	return orbit_path.get_path_length(path_offset) if has_orbit_path(path_offset) else 0.0

func get_orbit_revision(path_offset: float = 0.0) -> int:
	return orbit_path.get_path_revision(path_offset) if has_orbit_path(path_offset) else 0

func get_nearest_orbit_distance(point: Vector2, path_offset: float = 0.0) -> float:
	return orbit_path.nearest_distance(point, path_offset) if has_orbit_path(path_offset) else 0.0

func get_orbit_point(distance: float, path_offset: float = 0.0) -> Vector2:
	return orbit_path.point_at(distance, path_offset) if has_orbit_path(path_offset) else global_position

func get_orbit_forward(distance: float, path_offset: float = 0.0) -> Vector2:
	return orbit_path.tangent_at(distance, path_offset) if has_orbit_path(path_offset) else Vector2.ZERO

func get_orbit_outward(distance: float, path_offset: float = 0.0) -> Vector2:
	return orbit_path.normal_at(distance, path_offset) if has_orbit_path(path_offset) else Vector2.ZERO

func get_orbit_normal_angle(distance: float, path_offset: float = 0.0) -> float:
	return orbit_path.normal_angle_at(distance, path_offset) if has_orbit_path(path_offset) else 0.0

func get_smoothed_orbit_normal_angle(distance: float, blend_distance: float, path_offset: float = 0.0) -> float:
	return orbit_path.smoothed_normal_angle_at(distance, blend_distance, path_offset) if has_orbit_path(path_offset) else 0.0

func get_orbit_tangent(point: Vector2, path_offset: float = 0.0, body_dir: float = 1.0) -> Vector2:
	return get_orbit_forward(get_nearest_orbit_distance(point, path_offset), path_offset) * body_dir
	
func pull_at(point: Vector2, receiving_radius: float = 0.0, path_offset: float = 0.0, tracked_distance: float = NAN) -> Vector2:
	if not has_orbit_path(path_offset):
		return Vector2.ZERO
	var distance: float = get_nearest_orbit_distance(point, path_offset) if is_nan(tracked_distance) else tracked_distance
	var nearest_point: Vector2 = get_orbit_point(distance, path_offset)
	return point.direction_to(nearest_point) * pull_strength * influence_at(point, receiving_radius)

func orbit_influence_at(point: Vector2, receiving_radius: float = 0.0) -> float:
	return influence_at(point, receiving_radius)

func get_distance_to_orbit(point: Vector2, path_offset: float = 0.0) -> float:
	var nearest_point: Vector2 = get_orbit_point(get_nearest_orbit_distance(point, path_offset), path_offset)
	return to_local(point).distance_to(to_local(nearest_point))

func influence_at(point: Vector2, receiving_radius: float = 0.0) -> float:
	if not has_orbit_path():
		return 0.0

	var center_distance: float = get_distance_to_orbit(point)
	var edge_distance: float = maxf(center_distance - receiving_radius, 0.0)
	var weight: float = clampf(
		1.0 - edge_distance / get_scaled_attraction_range(),
		0.0, 1.0
	)
	return weight * weight * (3.0 - 2.0 * weight)

func get_attraction_outlines() -> Array[PackedVector2Array]:
	return _attraction_outlines

func _rebuild_attraction_outlines() -> void:
	_attraction_outlines.clear()
	queue_redraw()
	if not has_orbit_path():
		return
	var points: PackedVector2Array = orbit_path.transform * orbit_path.curve.get_baked_points()
	if points.size() > 1 and points[0].is_equal_approx(points[points.size() - 1]):
		points.remove_at(points.size() - 1)
	if points.size() < 3:
		return
	var reach: float = get_scaled_attraction_range()
	# Buffer both sides of the closed path, including self-crossing shapes.
	var boundaries: Array[PackedVector2Array] = Geometry2D.offset_polyline(
		points, reach, Geometry2D.JOIN_ROUND, Geometry2D.END_JOINED
	)
	for boundary in boundaries:
		if boundary.size() < 3:
			continue
		boundary.append(boundary[0])
		_attraction_outlines.append(boundary)
	
func _draw() -> void:
	#if not Engine.is_editor_hint():
		#return

	for outline in _attraction_outlines:
		draw_polyline(outline, Color(tint, 0.5), 1.0, true)
	if is_instance_valid(orbit_path) and orbit_path.curve != null:
		var points: PackedVector2Array = orbit_path.transform * orbit_path.curve.get_baked_points()
		if points.size() >= 2:
			draw_polyline(points, Color(tint, 1), 1.0, true)
