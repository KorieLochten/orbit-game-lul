@tool
class_name OrbitPath
extends Path2D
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


func get_path_length() -> float:
	return curve.get_baked_length() if curve != null else 0.0


func nearest_distance(world_point: Vector2) -> float:
	if get_path_length() <= 0.0:
		return 0.0
	return curve.get_closest_offset(to_local(world_point))


func point_at(distance: float) -> Vector2:
	var path_length: float = get_path_length()
	if path_length <= 0.0:
		return global_position
	return to_global(curve.sample_baked(fposmod(distance, path_length)))


func tangent_at(distance: float) -> Vector2:
	var path_length: float = get_path_length()
	if path_length <= 0.0:
		return Vector2.ZERO
	var points: PackedVector2Array = curve.get_baked_points()
	var remaining: float = fposmod(distance, path_length)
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


func normal_at(distance: float) -> Vector2:
	var tangent: Vector2 = tangent_at(distance)
	return Vector2(tangent.y, -tangent.x)


func normal_angle_at(distance: float) -> float:
	var path_length: float = get_path_length()
	if path_length <= 0.0:
		return 0.0
	var points: PackedVector2Array = curve.get_baked_points()
	var remaining: float = fposmod(distance, path_length)
	var completed_laps: float = floorf(distance / path_length)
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


func smoothed_normal_angle_at(distance: float, blend_distance: float) -> float:
	var path_length: float = get_path_length()
	if path_length <= 0.0:
		return 0.0
	if blend_distance <= 0.0:
		return normal_angle_at(distance)
	var window: float = minf(blend_distance, path_length * 0.125)
	var points: PackedVector2Array = curve.get_baked_points()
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

	var phase: float = fposmod(distance, path_length)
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
	angle += floorf(distance / path_length) * loop_turn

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

func get_bounding_radius() -> float:
	var radius: float = 0.0
	if curve != null:
		for point in curve.get_baked_points():
			radius = maxf(radius, point.length())
	return radius
	
	
func _draw():
	if not Engine.is_editor_hint():
		return
