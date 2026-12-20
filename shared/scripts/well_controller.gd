class_name WellController
extends Node

@export var switch_ratio: float = 1.3

@export var switch_delay: float = 0.2

signal well_entered(well: GravityWell)
signal well_exited(well: GravityWell)
signal orbit_candidate_changed(previous_well: GravityWell, well: GravityWell)

var candidate_well: GravityWell:
	get:
		return _candidate_well if is_instance_valid(_candidate_well) else null

var _body: OrbitalBody
var _candidate_well: GravityWell
var _candidate_well_id: int = 0
var _challenger: GravityWell
var _challenge_time: float = 0.0
var _inside_wells: Array[GravityWell] = []

func setup(body: OrbitalBody) -> void:
	_body = body
	reset()

func reset() -> void:
	_inside_wells.clear()
	set_candidate(null)
	_challenger = null
	_challenge_time = 0.0

func update(wells: Array[GravityWell], delta: float, hold_current: bool = false) -> void:
	_update_membership(wells)
	_update_candidate(wells, delta, hold_current)

func set_candidate(well: GravityWell) -> void:
	if not _can_offer_orbit(well):
		well = null
	var next_id: int = well.get_instance_id() if well != null else 0
	if next_id == _candidate_well_id:
		return
	var previous_well: GravityWell = candidate_well
	_candidate_well = well
	_candidate_well_id = next_id
	_challenger = null
	_challenge_time = 0.0
	orbit_candidate_changed.emit(previous_well, well)

func can_affect_body(well: GravityWell) -> bool:
	return (
		is_instance_valid(_body)
		and is_instance_valid(well)
		and not well.is_queued_for_deletion()
		and well != _body
		and not _body.is_ancestor_of(well)
		and (well.affects_mask & _body.gravity_layer) != 0
	)

func is_inside_any_well() -> bool:
	return not _inside_wells.is_empty()

func calculate_pull(wells: Array[GravityWell], ignored_well: GravityWell = null, tracked_well: GravityWell = null, tracked_distance: float = NAN) -> Vector2:
	var acceleration := Vector2.ZERO
	for well in wells:
		if well == ignored_well or not can_affect_body(well):
			continue
		var distance: float = tracked_distance if well == tracked_well else NAN
		acceleration += well.pull_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset, distance)
	return acceleration

func pull_from(well: GravityWell, tracked_distance: float = NAN) -> Vector2:
	if not can_affect_body(well):
		return Vector2.ZERO
	return well.pull_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset, tracked_distance)

func _update_membership(wells: Array[GravityWell]) -> void:
	var inside_now: Array[GravityWell] = []
	for well in wells:
		if not can_affect_body(well):
			continue
		if well.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset) <= 0.0:
			continue
		inside_now.append(well)
		if not _inside_wells.has(well):
			well_entered.emit(well)
	for previous_well in _inside_wells:
		if is_instance_valid(previous_well) and not inside_now.has(previous_well):
			well_exited.emit(previous_well)
	_inside_wells = inside_now

func _update_candidate(wells: Array[GravityWell], delta: float, hold_current: bool) -> void:
	if not is_instance_valid(_body):
		set_candidate(null)
		return
	var well: GravityWell = candidate_well
	if not _can_offer_orbit(well) or not wells.has(well):
		set_candidate(null)
	elif hold_current:
		return
	elif well.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset) < 0.002:
		set_candidate(null)

	var best: GravityWell
	var best_score: float = 0.004
	for candidate in wells:
		if not _can_offer_orbit(candidate):
			continue
		var score: float = candidate.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset)
		if score > best_score:
			best = candidate
			best_score = score
	if candidate_well == null:
		set_candidate(best)
		return
	if best == null or best == candidate_well:
		_challenger = null
		_challenge_time = 0.0
		return
	if best_score <= candidate_well.influence_at(_body.global_position, _body.mass_radius, _body.orbit_path_offset) * switch_ratio:
		_challenger = null
		_challenge_time = 0.0
		return
	if best != _challenger:
		_challenger = best
		_challenge_time = 0.0
	_challenge_time += delta
	if _challenge_time >= switch_delay:
		set_candidate(best)

func _can_offer_orbit(well: GravityWell) -> bool:
	return can_affect_body(well) and well.has_orbit_path(_body.orbit_path_offset)
