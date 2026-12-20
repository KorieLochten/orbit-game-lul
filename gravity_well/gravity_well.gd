@tool
class_name GravityWell
extends Node2D

@export_flags("Player:1", "Moon:2", "Planet:4", "Star:8")
var affects_mask: int = (
	GravityTypes.Layer.PLAYER
	| GravityTypes.Layer.MOON
)

var orbit_path: OrbitPath

@export_group("Orbit Path")
@export var orbit_path_settings: OrbitPathSettings:
	set(value):
		if orbit_path_settings == value:
			return
		if orbit_path_settings != null and orbit_path_settings.changed.is_connected(_rebuild_orbit_path):
			orbit_path_settings.changed.disconnect(_rebuild_orbit_path)
		orbit_path_settings = value
		if orbit_path_settings != null:
			orbit_path_settings.changed.connect(_rebuild_orbit_path)
		_rebuild_orbit_path()

@export var end_orbit: bool = false;

@export var base_orbit_speed: float = 150.0:
	set(value):
		if value > 0.0:
			base_orbit_speed = value

var source_body: OrbitalBody

var _attraction_outlines: Array[PackedVector2Array] = []
var _attraction_field: AttractionFieldVisual
var _boost_visual: BoostVisual

@export_group("Pull Field")

@export_range(1.0, 1000.0, 1.0, "or_greater") var attraction_range: float = 260.0:
	set(value):
		if value <= 0.0:
			return
		attraction_range = maxf(value, 1.0)
		_rebuild_attraction_outlines()

@export var pull_strength: float = 105.0

@export_group("Visual")
@export var tint: Color = Color(0.3, 0.7, 1.0):
	set(value):
		tint = value
		queue_redraw()
		_refresh_attraction_field()
		_refresh_boost_visual()

@export_range(0.5, 24.0, 0.5, "or_greater") var orbit_line_width: float = 2.0:
	set(value):
		orbit_line_width = maxf(value, 0.5)
		queue_redraw()

@export_group("Attraction Visual")

@export var show_attraction_field: bool = true:
	set(value):
		show_attraction_field = value
		_refresh_attraction_field()

@export_range(0.0, 1.0, 0.01) var attraction_field_opacity: float = 0.22:
	set(value):
		attraction_field_opacity = clampf(value, 0.0, 1.0)
		_refresh_attraction_field()

@export_group("Booster")

@export_range(0.0, 4.0, 0.1, "or_greater") var boost_multiplier: float = 0.0:
	set(value):
		boost_multiplier = clampf(value, 0.0, 4.0)
		_refresh_boost_visual()

@export var boost_direction: Vector2 = Vector2.ZERO:
	set(value):
		boost_direction = value.normalized() if not value.is_zero_approx() else Vector2.ZERO
		_refresh_boost_visual()

@export var show_boost_indicator: bool = true:
	set(value):
		show_boost_indicator = value
		_refresh_boost_visual()

@export_group("Debug Bounds")
@export var debug_show_orbit_bounds: bool = false:
	set(value):
		debug_show_orbit_bounds = value
		queue_redraw()

@export var debug_bounds_path_offset: float = 0.0:
	set(value):
		debug_bounds_path_offset = value
		queue_redraw()

@export var debug_show_attraction_bounds: bool = false:
	set(value):
		debug_show_attraction_bounds = value
		queue_redraw()
func _ready() -> void:
	add_to_group("gravity_wells")
	set_notify_transform(true)
	orbit_path = get_node_or_null("OrbitPath") as OrbitPath
	if orbit_path_settings != null and not orbit_path_settings.changed.is_connected(_rebuild_orbit_path):
		orbit_path_settings.changed.connect(_rebuild_orbit_path)
	_rebuild_orbit_path()
	_refresh_boost_visual()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		update_configuration_warnings()
		if debug_show_orbit_bounds or debug_show_attraction_bounds:
			queue_redraw()

func _get_configuration_warnings() -> PackedStringArray:
	if not is_equal_approx(global_transform.x.length(), global_transform.y.length()):
		return PackedStringArray(["Orbit movement expects uniform Scale. Use the same X and Y value."])
	return PackedStringArray()

func _rebuild_orbit_path() -> void:
	queue_redraw()
	if not is_inside_tree():
		return
	if orbit_path_settings == null:
		if is_instance_valid(orbit_path):
			remove_child(orbit_path)
			orbit_path.queue_free()
			orbit_path = null
		_rebuild_attraction_outlines()
		return
	if not is_instance_valid(orbit_path):
		orbit_path = OrbitPath.new()
		orbit_path.name = "OrbitPath"
		add_child(orbit_path)
		orbit_path.owner = get_tree().edited_scene_root

	orbit_path.rebuild_from_settings(orbit_path_settings)
	_rebuild_attraction_outlines()

func get_source_velocity() -> Vector2:
	return source_body.velocity if is_instance_valid(source_body) else Vector2.ZERO

func get_attraction_reach() -> float:
	return attraction_range * maxf(global_transform.x.length(), 0.001)

func get_focus_bounds(path_offset: float = 0.0) -> Rect2:
	if has_orbit_path(path_offset):
		return orbit_path.get_world_bounds(path_offset).expand(global_position)
	var reach: float = get_attraction_reach()
	return Rect2(global_position - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)

func has_boost() -> bool:
	return boost_multiplier > 0.0 and (not is_equal_approx(boost_multiplier, 1.0) or not boost_direction.is_zero_approx())

func get_boosted_velocity(body_velocity: Vector2) -> Vector2:
	if not has_boost():
		return body_velocity
	var direction: Vector2 = body_velocity.normalized()
	if not boost_direction.is_zero_approx():
		direction = (to_global(boost_direction) - global_position).normalized()
	return direction * body_velocity.length() * boost_multiplier

func has_orbit_path(path_offset: float = 0.0) -> bool:
	return orbit_path_settings != null and is_instance_valid(orbit_path) and orbit_path.get_path_length(path_offset) > 0.0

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
	var nearest_point: Vector2 = global_position
	if has_orbit_path(path_offset):
		var distance: float = get_nearest_orbit_distance(point, path_offset) if is_nan(tracked_distance) else tracked_distance
		nearest_point = get_orbit_point(distance, path_offset)
	return point.direction_to(nearest_point) * pull_strength * influence_at(point, receiving_radius, path_offset)

func orbit_influence_at(point: Vector2, receiving_radius: float = 0.0, path_offset: float = 0.0) -> float:
	return influence_at(point, receiving_radius, path_offset)

func get_distance_to_orbit(point: Vector2, path_offset: float = 0.0) -> float:
	var nearest_point: Vector2 = get_orbit_point(get_nearest_orbit_distance(point, path_offset), path_offset)
	return point.distance_to(nearest_point)

func influence_at(point: Vector2, receiving_radius: float = 0.0, path_offset: float = 0.0) -> float:
	var center_distance: float = get_distance_to_orbit(point, path_offset) if has_orbit_path(path_offset) else point.distance_to(global_position)
	var edge_distance: float = maxf(center_distance - receiving_radius, 0.0)
	var weight: float = clampf(
		1.0 - edge_distance / get_attraction_reach(),
		0.0, 1.0
	)
	return weight * weight * (3.0 - 2.0 * weight)

func get_attraction_outlines() -> Array[PackedVector2Array]:
	return _attraction_outlines

func _rebuild_attraction_outlines() -> void:
	_attraction_outlines.clear()
	queue_redraw()
	_refresh_attraction_field()
	if not has_orbit_path():
		var center_outline := PackedVector2Array()
		for i in range(65):
			var angle: float = TAU * float(i) / 64.0
			center_outline.append(Vector2.from_angle(angle) * attraction_range)
		_attraction_outlines.append(center_outline)
		return
	var points: PackedVector2Array = orbit_path.transform * orbit_path.curve.get_baked_points()
	if points.size() > 1 and points[0].is_equal_approx(points[points.size() - 1]):
		points.remove_at(points.size() - 1)
	if points.size() < 3:
		return
	var reach: float = attraction_range
	var boundaries: Array[PackedVector2Array] = Geometry2D.offset_polyline(
		points, reach, Geometry2D.JOIN_ROUND, Geometry2D.END_JOINED
	)
	for boundary in boundaries:
		if boundary.size() < 3:
			continue
		boundary.append(boundary[0])
		_attraction_outlines.append(boundary)

func _refresh_attraction_field() -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_attraction_field):
		_attraction_field = AttractionFieldVisual.new()
		_attraction_field.name = "AttractionField"
		add_child(_attraction_field, false, Node.INTERNAL_MODE_BACK)
	_attraction_field.configure(
		orbit_path, attraction_range, tint,
		attraction_field_opacity, show_attraction_field
	)

func _refresh_boost_visual() -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_boost_visual):
		_boost_visual = BoostVisual.new()
		_boost_visual.name = "BoostVisual"
		add_child(_boost_visual, false, Node.INTERNAL_MODE_BACK)
	_boost_visual.configure(boost_direction, boost_multiplier, show_boost_indicator and has_boost(), tint)
	
func _draw() -> void:
	if is_instance_valid(orbit_path) and orbit_path.curve != null:
		var points: PackedVector2Array = orbit_path.transform * orbit_path.curve.get_baked_points()
		if points.size() >= 2:
			draw_polyline(points, Color(tint, 1), orbit_line_width, true)

	if not Engine.is_editor_hint():
		return
	for outline in _attraction_outlines:
		draw_polyline(outline, Color(tint, 0.5), 1.0, true)
	if debug_show_orbit_bounds:
		if has_orbit_path(debug_bounds_path_offset):
			_draw_world_bounds(orbit_path.get_world_bounds(debug_bounds_path_offset), Color(0.1, 1.0, 0.85, 0.95))
		else:
			_draw_world_bounds(_get_attraction_outline_world_bounds(), Color(0.1, 1.0, 0.85, 0.95))
	if debug_show_attraction_bounds:
		_draw_world_bounds(_get_attraction_outline_world_bounds(), Color(1.0, 0.65, 0.1, 0.95))

func _get_attraction_outline_world_bounds() -> Rect2:
	if not has_orbit_path():
		var reach: float = get_attraction_reach()
		return Rect2(global_position - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
	var bounds := Rect2()
	var has_point := false
	for outline in _attraction_outlines:
		for point in outline:
			var world_point: Vector2 = to_global(point)
			if not has_point:
				bounds = Rect2(world_point, Vector2.ZERO)
				has_point = true
			else:
				bounds = bounds.expand(world_point)
	return bounds

func _draw_world_bounds(bounds: Rect2, color: Color) -> void:
	if not bounds.has_area():
		return
	var corners := PackedVector2Array([
		to_local(bounds.position),
		to_local(Vector2(bounds.end.x, bounds.position.y)),
		to_local(bounds.end),
		to_local(Vector2(bounds.position.x, bounds.end.y)),
		to_local(bounds.position),
	])
	draw_polyline(corners, color, 2.0, true)
	draw_circle(to_local(bounds.get_center()), 3.0, color)
