@tool
class_name OrbitPath
extends Path2D

var _offset_curves: Dictionary = {}
var _source_curve: Curve2D
var _basis_metric := Vector4.ZERO
var _shape_revision: int = 0

func rebuild_from_settings(settings: OrbitPathSettings) -> void:
	if settings == null:
		curve = null
		return
	match settings.shape:
		OrbitPathSettings.Shape.CIRCLE:
			rebuild_circle(settings.radius)
		OrbitPathSettings.Shape.RECTANGLE:
			rebuild_rectangle(settings.rectangle_size)
		OrbitPathSettings.Shape.TRIANGLE:
			rebuild_triangle(settings.triangle_size)
		OrbitPathSettings.Shape.ELLIPSE:
			rebuild_ellipse(settings.ellipse_size)
		OrbitPathSettings.Shape.POLYGON:
			rebuild_regular_polygon(settings.radius, settings.polygon_sides)
		OrbitPathSettings.Shape.LISSAJOUS:
			rebuild_lissajous(settings.lissajous_radii)

func get_world_distance_scale() -> float:
	return maxf(global_transform.x.length(), 0.001)

func rebuild_circle(radius: float, segments: int = 64) -> void:
	curve = Curve2D.new()

	var point_count: int = maxi(segments, 3)

	for i in range(point_count):
		var angle: float = TAU * float(i) / float(point_count)
		curve.add_point(Vector2.from_angle(angle) * maxf(radius, 0.0))

	curve.add_point(curve.get_point_position(0))


func rebuild_rectangle(size: Vector2) -> void:
	curve = Curve2D.new()

	var half_size: Vector2 = size.abs() * 0.5

	curve.add_point(Vector2(-half_size.x, -half_size.y))
	curve.add_point(Vector2(half_size.x, -half_size.y))
	curve.add_point(Vector2(half_size.x, half_size.y))
	curve.add_point(Vector2(-half_size.x, half_size.y))
	curve.add_point(Vector2(-half_size.x, -half_size.y))


func rebuild_triangle(size: Vector2) -> void:
	curve = Curve2D.new()
	var half_size: Vector2 = size.abs() * 0.5
	curve.add_point(Vector2(0.0, -half_size.y))
	curve.add_point(Vector2(half_size.x, half_size.y))
	curve.add_point(Vector2(-half_size.x, half_size.y))
	curve.add_point(curve.get_point_position(0))


func rebuild_ellipse(size: Vector2, segments: int = 64) -> void:
	curve = Curve2D.new()
	var half_size: Vector2 = size.abs() * 0.5
	var point_count: int = maxi(segments, 3)
	for i in range(point_count):
		var angle: float = TAU * float(i) / float(point_count)
		curve.add_point(Vector2(cos(angle) * half_size.x, sin(angle) * half_size.y))
	curve.add_point(curve.get_point_position(0))


func rebuild_regular_polygon(radius: float, sides: int, start_angle: float = -PI / 2.0) -> void:
	curve = Curve2D.new()
	var point_count: int = maxi(sides, 3)
	for i in range(point_count):
		var angle: float = start_angle + TAU * float(i) / float(point_count)
		curve.add_point(Vector2.from_angle(angle) * maxf(radius, 0.0))
	curve.add_point(curve.get_point_position(0))

func rebuild_lissajous(
	radii: Vector2,
	a: int = 1,
	b: int = 2,
	phase_shift: float = 0.0,
	segments: int = 128
) -> void:
	curve = Curve2D.new()
	var point_count: int = maxi(segments, 3)

	for i in range(point_count):
		var t: float = float(i) / float(point_count) * TAU

		var point := Vector2(
			radii.x * sin(a * t + phase_shift),
			radii.y * sin(b * t)
		)

		curve.add_point(point)

	curve.add_point(curve.get_point_position(0))

func get_world_bounds(path_offset: float = 0.0) -> Rect2:
	var route: Curve2D = _get_curve(path_offset)
	if route == null:
		return Rect2(global_position, Vector2.ZERO)

	var points: PackedVector2Array = route.get_baked_points()
	if points.is_empty():
		return Rect2(global_position, Vector2.ZERO)

	var bounds := Rect2(to_global(points[0]), Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(to_global(point))
	return bounds

func get_path_length(path_offset: float = 0.0) -> float:
	var route: Curve2D = _get_curve(path_offset)
	return route.get_baked_length() * get_world_distance_scale() if route != null else 0.0

func get_path_revision(path_offset: float = 0.0) -> int:
	_get_curve(path_offset)
	return hash([curve.get_instance_id(), _shape_revision, path_offset]) if curve != null else 0

func nearest_distance(world_point: Vector2, path_offset: float = 0.0) -> float:
	var route: Curve2D = _get_curve(path_offset)
	if route == null or route.get_baked_length() <= 0.0:
		return 0.0
	return route.get_closest_offset(to_local(world_point)) * get_world_distance_scale()

func nearest_distance_near(world_point: Vector2, reference: float, search_distance: float, path_offset: float = 0.0) -> float:
	var route: Curve2D = _get_curve(path_offset)
	var path_length: float = route.get_baked_length() if route != null else 0.0
	if path_length <= 0.0:
		return 0.0
	var distance_scale: float = get_world_distance_scale()
	var local_reference: float = reference / distance_scale
	var window: float = minf(maxf(search_distance / distance_scale, 0.0), path_length * 0.2)
	if window <= 0.0:
		return reference
	var local_point: Vector2 = to_local(world_point)
	var points: PackedVector2Array = route.get_baked_points()
	var travelled: float = 0.0
	var best_distance: float = local_reference
	var best_error: float = INF
	for i in range(points.size() - 1):
		var segment: Vector2 = points[i + 1] - points[i]
		var segment_length: float = segment.length()
		if segment_length <= 0.0:
			continue
		var midpoint: float = travelled + segment_length * 0.5
		var lap: float = roundf((local_reference - midpoint) / path_length)
		var start: float = travelled + lap * path_length
		var lower: float = maxf(start, local_reference - window)
		var upper: float = minf(start + segment_length, local_reference + window)
		travelled += segment_length
		if lower > upper:
			continue
		var first: Vector2 = points[i] + segment * ((lower - start) / segment_length)
		var last: Vector2 = points[i] + segment * ((upper - start) / segment_length)
		var clipped: Vector2 = last - first
		var weight: float = 0.0
		if clipped.length_squared() > 0.0:
			weight = clampf((local_point - first).dot(clipped) / clipped.length_squared(), 0.0, 1.0)
		var candidate: float = lerpf(lower, upper, weight)
		var error: float = local_point.distance_squared_to(first + clipped * weight)
		var tied_error: bool = is_equal_approx(error, best_error)
		if (not tied_error and error < best_error) or (tied_error and absf(candidate - local_reference) < absf(best_distance - local_reference)):
			best_error = error
			best_distance = candidate
	return best_distance * distance_scale

func point_at(distance: float, path_offset: float = 0.0) -> Vector2:
	var route: Curve2D = _get_curve(path_offset)
	var path_length: float = route.get_baked_length() if route != null else 0.0
	if path_length <= 0.0:
		return global_position
	return to_global(route.sample_baked(fposmod(distance / get_world_distance_scale(), path_length)))

func tangent_at(distance: float, path_offset: float = 0.0) -> Vector2:
	var route: Curve2D = _get_curve(path_offset)
	var path_length: float = route.get_baked_length() if route != null else 0.0
	if path_length <= 0.0:
		return Vector2.ZERO
	var points: PackedVector2Array = route.get_baked_points()
	var remaining: float = fposmod(distance / get_world_distance_scale(), path_length)
	var segment: Vector2 = Vector2.ZERO
	for i in range(points.size() - 1):
		var next_segment: Vector2 = points[i + 1] - points[i]
		var segment_length: float = next_segment.length()
		if segment_length <= 0.0:
			continue
		segment = next_segment
		if remaining < segment_length:
			break
		remaining -= segment_length
	var world_direction: Vector2 = global_transform.x * segment.x + global_transform.y * segment.y
	return world_direction.normalized()


func normal_at(distance: float, path_offset: float = 0.0) -> Vector2:
	var tangent: Vector2 = tangent_at(distance, path_offset)
	return Vector2(tangent.y, -tangent.x)

func normal_angle_at(distance: float, path_offset: float = 0.0) -> float:
	var route: Curve2D = _get_curve(path_offset)
	var path_length: float = route.get_baked_length() if route != null else 0.0
	if path_length <= 0.0:
		return 0.0
	var points: PackedVector2Array = route.get_baked_points()
	var local_distance: float = distance / get_world_distance_scale()
	var remaining: float = fposmod(local_distance, path_length)
	var completed_laps: float = floorf(local_distance / path_length)
	var first_angle: float = 0.0
	var previous_angle: float = 0.0
	var unwrapped_angle: float = 0.0
	var sampled_angle: float = 0.0
	var has_segment: bool = false
	var found_sample: bool = false
	for i in range(points.size() - 1):
		var segment: Vector2 = points[i + 1] - points[i]
		var segment_length: float = segment.length()
		if segment_length <= 0.0:
			continue
		var direction: Vector2 = global_transform.x * segment.x + global_transform.y * segment.y
		var angle: float = Vector2(direction.y, -direction.x).angle()
		if not has_segment:
			first_angle = angle
			unwrapped_angle = angle
			has_segment = true
		else:
			unwrapped_angle += angle_difference(previous_angle, angle)
		previous_angle = angle
		if not found_sample:
			sampled_angle = unwrapped_angle
			if remaining < segment_length:
				found_sample = true
			else:
				remaining -= segment_length
	if not has_segment:
		return 0.0
	
	var loop_turn: float = unwrapped_angle - first_angle + angle_difference(previous_angle, first_angle)
	loop_turn = roundf(loop_turn / TAU) * TAU
	return sampled_angle + completed_laps * loop_turn


func smoothed_normal_angle_at(distance: float, blend_distance: float, path_offset: float = 0.0) -> float:
	var route: Curve2D = _get_curve(path_offset)
	var path_length: float = route.get_baked_length() if route != null else 0.0
	if path_length <= 0.0:
		return 0.0
	if blend_distance <= 0.0:
		return normal_angle_at(distance, path_offset)
	var distance_scale: float = get_world_distance_scale()
	var local_distance: float = distance / distance_scale
	var window: float = minf(blend_distance / distance_scale, path_length * 0.125)
	var points: PackedVector2Array = route.get_baked_points()
	var corner_distances: PackedFloat64Array = []
	var edge_angles: PackedFloat64Array = []
	var travelled: float = 0.0
	for i in range(points.size() - 1):
		var segment: Vector2 = points[i + 1] - points[i]
		var segment_length: float = segment.length()
		if segment_length <= 0.0:
			continue
		var direction: Vector2 = global_transform.x * segment.x + global_transform.y * segment.y
		corner_distances.append(travelled)
		edge_angles.append(Vector2(direction.y, -direction.x).angle())
		travelled += segment_length
	if edge_angles.is_empty():
		return 0.0

	var phase: float = fposmod(local_distance, path_length)
	var angle: float = edge_angles[0]
	var corner_turns: PackedFloat64Array = []
	var loop_turn: float = 0.0
	for i in range(edge_angles.size()):
		var previous: int = (i + edge_angles.size() - 1) % edge_angles.size()
		var turn: float = angle_difference(edge_angles[previous], edge_angles[i])
		corner_turns.append(turn)
		loop_turn += turn
		if i > 0 and phase >= corner_distances[i]:
			angle += turn
	loop_turn = roundf(loop_turn / TAU) * TAU
	angle += floorf(local_distance / path_length) * loop_turn

	for i in range(corner_turns.size()):
		var offset: float = phase - corner_distances[i]
		if offset > path_length * 0.5:
			offset -= path_length
		elif offset < -path_length * 0.5:
			offset += path_length
		if absf(offset) >= window:
			continue
		var weight: float = (offset + window) / (2.0 * window)
		var smooth_weight: float = weight * weight * (3.0 - 2.0 * weight)
		var sharp_weight: float = 1.0 if offset >= 0.0 else 0.0
		angle += corner_turns[i] * (smooth_weight - sharp_weight)
	return angle

func _clear_offset_curves() -> void:
	_offset_curves.clear()
	_shape_revision += 1


func _get_curve(path_offset: float) -> Curve2D:
	if curve == null:
		return null
	if _source_curve != curve:
		if _source_curve != null and _source_curve.changed.is_connected(_clear_offset_curves):
			_source_curve.changed.disconnect(_clear_offset_curves)
		_source_curve = curve
		_source_curve.changed.connect(_clear_offset_curves)
		_clear_offset_curves()
	var metric := Vector4(global_transform.x.length_squared(), global_transform.y.length_squared(), global_transform.x.dot(global_transform.y), global_transform.determinant())
	if not metric.is_equal_approx(_basis_metric):
		_basis_metric = metric
		_clear_offset_curves()
	if is_zero_approx(path_offset):
		return curve
	if _offset_curves.has(path_offset):
		return _offset_curves[path_offset]
	var route := Curve2D.new()
	route.bake_interval = curve.bake_interval
	var points: PackedVector2Array = curve.get_baked_points()
	var travelled: float = 0.0
	var distance_scale: float = get_world_distance_scale()
	for i in range(points.size() - 1):
		var normal_angle: float = smoothed_normal_angle_at(travelled * distance_scale, curve.bake_interval * 2.0 * distance_scale)
		var world_offset: Vector2 = Vector2.from_angle(normal_angle) * path_offset
		var local_offset: Vector2 = to_local(global_position + world_offset)
		route.add_point(points[i] + local_offset)
		travelled += points[i].distance_to(points[i + 1])
	if route.point_count > 0:
		route.add_point(route.get_point_position(0))
	_offset_curves[path_offset] = route
	return route


func get_bounding_radius() -> float:
	var radius: float = 0.0
	if curve != null:
		for point in curve.get_baked_points():
			radius = maxf(radius, global_position.distance_to(to_global(point)))
	return radius
	
	
func _draw():
	if not Engine.is_editor_hint():
		return
