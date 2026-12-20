class_name IndicatorManager
extends CanvasLayer

@export_range(20.0, 200.0, 1.0) var edge_margin: float = 72.0
@export_range(1.0, 1000.0, 1.0, "or_greater") var pixels_per_meter: float = 100.0
@export_range(0.05, 1.0, 0.05) var selection_update_interval: float = 0.2
@export_range(40.0, 160.0, 5.0) var arrow_spacing: float = 80.0

var _world: OrbitWorld
var _player: Player
var _objective_indicator: WellIndicator
var _orbit_indicators: Array[WellIndicator] = []
var _selection_time: float = 0.0

func setup(world: OrbitWorld, player: Player) -> void:
	_world = world
	_player = player
	_player.orbit_controller.orbit_changed.connect(_on_orbit_changed)
	_player.flight_controller.flight_state_updated.connect(_on_flight_state_updated)
	refresh()

func _process(delta: float) -> void:
	if not is_instance_valid(_world) or not is_instance_valid(_player):
		return
	if _player.flight_controller.flight_state == FlightController.FlightState.CHARGING:
		_selection_time += delta
		if _selection_time >= selection_update_interval:
			_selection_time = 0.0
			_refresh_orbit_choices()
	var canvas_transform: Transform2D = _world.get_canvas_transform()
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if is_instance_valid(_objective_indicator):
		_objective_indicator.update_display(canvas_transform, viewport_size)
	for indicator in _orbit_indicators:
		if is_instance_valid(indicator):
			indicator.update_display(canvas_transform, viewport_size)
	for edge in [WellIndicator.ScreenEdge.LEFT, WellIndicator.ScreenEdge.RIGHT, WellIndicator.ScreenEdge.TOP, WellIndicator.ScreenEdge.BOTTOM]:
		_layout_edge(edge, viewport_size)

func _layout_edge(edge: int, viewport_size: Vector2) -> void:
	var indicators: Array[WellIndicator] = []
	for indicator in _orbit_indicators:
		if is_instance_valid(indicator) and indicator.visible and indicator.screen_edge == edge:
			indicators.append(indicator)
	if indicators.is_empty():
		return
	var vertical: bool = edge == WellIndicator.ScreenEdge.LEFT or edge == WellIndicator.ScreenEdge.RIGHT
	indicators.sort_custom(func(a: WellIndicator, b: WellIndicator) -> bool:
		return (a.position.y < b.position.y) if vertical else (a.position.x < b.position.x)
	)
	var extent: float = viewport_size.y if vertical else viewport_size.x
	var inset: float = minf(edge_margin + arrow_spacing, extent * 0.4)
	var lower: float = inset
	var upper: float = extent - inset
	var gap: float = minf(arrow_spacing, (upper - lower) / float(indicators.size() - 1)) if indicators.size() > 1 else 0.0
	var positions: Array[float] = []
	for indicator in indicators:
		var coordinate: float = indicator.position.y if vertical else indicator.position.x
		coordinate = clampf(coordinate, lower, upper)
		if not positions.is_empty():
			coordinate = maxf(coordinate, positions[positions.size() - 1] + gap)
		positions.append(coordinate)
	positions[positions.size() - 1] = minf(positions[positions.size() - 1], upper)
	for index in range(positions.size() - 2, -1, -1):
		positions[index] = minf(positions[index], positions[index + 1] - gap)
	for index in indicators.size():
		if vertical:
			indicators[index].position.y = positions[index]
		else:
			indicators[index].position.x = positions[index]

func refresh() -> void:
	if not is_instance_valid(_world) or not is_instance_valid(_player):
		_clear_indicators()
		return
	_selection_time = 0.0
	match _player.flight_controller.flight_state:
		FlightController.FlightState.ORBITING:
			_clear_orbit_indicators()
			var objective: GravityWell = _find_objective()
			if is_instance_valid(_objective_indicator) and _objective_indicator.target != objective:
				_clear_objective()
			if objective != null and not is_instance_valid(_objective_indicator):
				_objective_indicator = _add_indicator(objective, true)
		FlightController.FlightState.CHARGING:
			_clear_objective()
			_refresh_orbit_choices()
		_:
			_clear_indicators()

func _refresh_orbit_choices() -> void:
	if _player.flight_controller.flight_state != FlightController.FlightState.CHARGING:
		_clear_orbit_indicators()
		return
	var current_orbit: GravityWell = _player.orbit_controller.orbit_well
	if current_orbit == null:
		_clear_orbit_indicators()
		return
	var nearby: Array[GravityWell] = []
	for well in _world.get_nearby_wells(_player, current_orbit, _world.nearby_well_range * 1.15):
		var existing: WellIndicator = _find_orbit_indicator(well)
		var limit: float = _world.nearby_well_range * (1.15 if existing != null else 1.0)
		if current_orbit.global_position.distance_to(well.global_position) <= limit:
			nearby.append(well)
	for indicator in _orbit_indicators.duplicate():
		if not is_instance_valid(indicator.target) or not nearby.has(indicator.target):
			_orbit_indicators.erase(indicator)
			remove_child(indicator)
			indicator.queue_free()
	for well in nearby:
		if _find_orbit_indicator(well) == null:
			_orbit_indicators.append(_add_indicator(well, false))

func _find_orbit_indicator(well: GravityWell) -> WellIndicator:
	for indicator in _orbit_indicators:
		if is_instance_valid(indicator) and indicator.target == well:
			return indicator
	return null

func _find_objective() -> GravityWell:
	var level: OrbitLevel = _world.get_current_level()
	if not is_instance_valid(level):
		return null
	var current_well: GravityWell = _player.orbit_controller.orbit_well
	var origin: Vector2 = current_well.global_position if is_instance_valid(current_well) else _player.global_position
	var best: GravityWell
	var best_distance: float = INF
	for well in level.get_gravity_wells():
		if not well.end_orbit or not _player.well_controller.can_affect_body(well):
			continue
		var distance: float = origin.distance_to(well.global_position)
		if distance < best_distance:
			best = well
			best_distance = distance
	return best

func _add_indicator(well: GravityWell, objective: bool) -> WellIndicator:
	var indicator := WellIndicator.new()
	add_child(indicator)
	indicator.configure(well, _player, objective, edge_margin, pixels_per_meter)
	return indicator

func _clear_indicators() -> void:
	_clear_objective()
	_clear_orbit_indicators()

func _clear_objective() -> void:
	if is_instance_valid(_objective_indicator):
		remove_child(_objective_indicator)
		_objective_indicator.queue_free()
	_objective_indicator = null

func _clear_orbit_indicators() -> void:
	for indicator in _orbit_indicators:
		if is_instance_valid(indicator):
			remove_child(indicator)
			indicator.queue_free()
	_orbit_indicators.clear()

func _on_orbit_changed(_previous_well: GravityWell, _well: GravityWell) -> void:
	call_deferred("refresh")

func _on_flight_state_updated(_state: FlightController.FlightState) -> void:
	refresh()
