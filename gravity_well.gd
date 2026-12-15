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
@export var orbit_speed: float = 150.0
@export var pull_strength: float = 105.0
@export var tint: Color = Color(0.3, 0.7, 1.0):
	set(value):
		tint = value
		queue_redraw()
		
@export var scale_factor: float = 2.0:
	set(value):
		scale_factor = value;
		queue_redraw()

func _ready() -> void:
	add_to_group("gravity_wells")
	
func pull_at(point: Vector2) -> Vector2:
	return point.direction_to(global_position) * pull_strength * influence_at(point)

func capture_at(point: Vector2) -> float:
	var distance: float = global_position.distance_to(point)
	var fade_width: float = maxf(influence_radius - orbit_radius * 1.4 * scale_factor, 1.0)
	var weight: float = clampf((influence_radius - distance) / fade_width, 0.0, 1.0)
	return weight * weight * (3.0 - 2.0 * weight)

func influence_at(point: Vector2) -> float:
	var distance: float = global_position.distance_to(point)

	var weight: float = clampf(1.0 - distance / influence_radius * scale_factor, 0.0, 1.0)
	return weight * weight * (3.0 - 2.0 * weight)
	
func _draw() -> void:
	#if not Engine.is_editor_hint():
		#return

	draw_circle(Vector2.ZERO, influence_radius * scale_factor, Color(tint, 0.025))
	draw_arc(Vector2.ZERO, influence_radius * scale_factor, 0.0, TAU, 128, Color(tint, 0.2), 1.0, true)
	draw_arc(Vector2.ZERO, orbit_radius * scale_factor, 0.0, TAU, 96, Color(tint, 0.7), 1.0, true)
	draw_circle(Vector2.ZERO, 28.0, Color(tint, 0.3))
