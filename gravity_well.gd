@tool
class_name GravityWell
extends Node2D

@export var influence_radius: float = 380.0:
	set(value):
		influence_radius = maxf(value, 1.0)
		queue_redraw()
@export var orbit_radius: float = 120.0:
	set(value):
		orbit_radius = maxf(value, 1.0)
		queue_redraw()

@export var base_orbit_speed: float = 150.0:
	set(value):
		if value > 0.0:
			base_orbit_speed = value
			
@export_enum("Clockwise:1", "Counterclockwise:-1") var orbit_dir: int = 1:
	set(value):
		orbit_dir = -1 if value < 0 else 1

@export var pull_strength: float = 105.0
@export var tint: Color = Color(0.3, 0.7, 1.0):
	set(value):
		tint = value
		queue_redraw()
		
@export var scale_factor: float = 1.0:
	set(value):
		scale_factor = maxf(value, 0.01)
		queue_redraw()

func _ready() -> void:
	add_to_group("gravity_wells")

func get_scaled_influence_radius() -> float:
	return influence_radius * scale_factor

func get_scaled_orbit_radius() -> float:
	return orbit_radius * scale_factor

func get_orbit_tangent(point: Vector2) -> Vector2:
	var outward: Vector2 = global_position.direction_to(point)
	if outward.is_zero_approx():
		outward = Vector2.RIGHT
	return Vector2(-outward.y, outward.x) * orbit_dir
	
func pull_at(point: Vector2) -> Vector2:
	return point.direction_to(global_position) * pull_strength * influence_at(point)

func capture_at(point: Vector2) -> float:
	var distance: float = global_position.distance_to(point)
	var scaled_influence_radius: float = get_scaled_influence_radius()
	var scaled_orbit_radius: float = get_scaled_orbit_radius()
	var fade_width: float = maxf(scaled_influence_radius - scaled_orbit_radius * 1.4, 1.0)
	var weight: float = clampf((scaled_influence_radius - distance) / fade_width, 0.0, 1.0)
	return weight * weight * (3.0 - 2.0 * weight)

func influence_at(point: Vector2) -> float:
	var distance: float = global_position.distance_to(point)

	var weight: float = clampf(1.0 - distance / get_scaled_influence_radius(), 0.0, 1.0)
	return weight * weight * (3.0 - 2.0 * weight)
	
func _draw() -> void:
	#if not Engine.is_editor_hint():
		#return

	var scaled_influence_radius: float = get_scaled_influence_radius()
	var scaled_orbit_radius: float = get_scaled_orbit_radius()
	draw_circle(Vector2.ZERO, scaled_influence_radius, Color(tint, 0.025))
	draw_arc(Vector2.ZERO, scaled_influence_radius, 0.0, TAU, 128, Color(tint, 0.2), 1.0, true)
	draw_arc(Vector2.ZERO, scaled_orbit_radius, 0.0, TAU, 96, Color(tint, 0.7), 1.0, true)
	draw_circle(Vector2.ZERO, 28.0 * scale_factor, Color(tint, 0.3))
