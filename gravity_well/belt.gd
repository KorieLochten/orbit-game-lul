@tool
class_name AsteroidBelt
extends Node2D

const OBJECT_SCENE: PackedScene = preload("res://gravity_well/belt_object.tscn")
const SHEET: Texture2D = preload("res://shared/art/sprite_sheets/asteroid_belt_spritesheet.png")
const CATALOG_PATH := "res://shared/art/sprite_sheets/asteroid_belt_spritesheet.json"

@export_group("Path")

@export var well: GravityWell

@export var path_offset: float = 130.0

@export var belt_speed: float = 80.0

@export_group("Opening")

@export_range(0.0, 2000.0, 1.0, "or_greater") var window_width: float = 300.0

@export_range(0.0, 1.0, 0.01) var window_start: float = 0.0

@export_group("Objects")

@export_range(0, 128, 1) var object_count: int = 24

@export var allowed_ids: Array[StringName] = [&"asteroid1", &"asteroid2", &"asteroid3", &"asteroid4"]

@export var random_seed: int = 1

@export_range(0.05, 3.0, 0.05, "or_greater") var object_scale: float = 0.5

@export_range(0.1, 1.0, 0.05) var hitbox_scale: float = 0.75

var _orbit_path: OrbitPath
var _frames: Dictionary = {}
var _bounds_by_frame: Dictionary = {}
var _sheet_image: Image
var _cell_size := Vector2i.ZERO
var _columns: int = 0
var _rows: int = 0
var _objects: Array[BeltObject] = []
var _spawn_key: String = ""
var _max_hitbox_radius: float = 0.0
var _travel: float = 0.0
var _collision_active: bool = false

func _ready() -> void:
	_load_catalog()
	set_process(Engine.is_editor_hint())
	set_physics_process(not Engine.is_editor_hint())
	_update_layout()

func setup(orbit_path: OrbitPath) -> void:
	_orbit_path = orbit_path
	if is_inside_tree():
		_update_layout()

func _process(_delta: float) -> void:
	_update_layout()

func _physics_process(delta: float) -> void:
	_travel += belt_speed * delta
	_update_layout()

func _get_orbit_path() -> OrbitPath:
	if is_instance_valid(well):
		return well.orbit_path if is_instance_valid(well.orbit_path) else null
	return _orbit_path if is_instance_valid(_orbit_path) else null

func _load_catalog() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	_sheet_image = SHEET.get_image()
	if data is Dictionary and data.get("frames") is Dictionary:
		_frames = data["frames"]
		_columns = int(data.get("columns", 0))
		_rows = int(data.get("rows", 0))
		var size: Array = data.get("cell_size", [])
		if size.size() == 2:
			_cell_size = Vector2i(int(size[0]), int(size[1]))
	if _sheet_image == null or _frames.is_empty() or _columns <= 0 or _rows <= 0 or _cell_size.x <= 0 or _cell_size.y <= 0:
		push_error("Asteroid belt could not load its sprite sheet or frame map.")
		return
	if _sheet_image.get_size() != Vector2i(_columns, _rows) * _cell_size:
		push_error("Asteroid belt sprite sheet size does not match its frame map.")
		_frames.clear()
		return
	for id in _frames:
		var frame: int = int(_frames[id])
		if frame < 0 or frame >= _columns * _rows or _bounds_by_frame.has(frame):
			continue
		var cell := Rect2i(Vector2i(frame % _columns, frame / _columns) * _cell_size, _cell_size)
		_bounds_by_frame[frame] = _sheet_image.get_region(cell).get_used_rect()

func _valid_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in allowed_ids:
		if _frames.has(String(id)) and _bounds_by_frame.has(int(_frames[String(id)])):
			ids.append(id)
	return ids

func _update_layout() -> void:
	if _sheet_image == null:
		return
	var ids := _valid_ids()
	var next_key := str([object_count, ids, random_seed, object_scale, hitbox_scale])
	if next_key != _spawn_key:
		_rebuild_objects(ids)
		_spawn_key = next_key
	var path := _get_orbit_path()
	var length: float = path.get_path_length(path_offset) if path != null else 0.0
	var usable := length > 2.0 * _max_hitbox_radius + 1.0 and not _objects.is_empty()
	_set_objects_active(usable)
	if not usable:
		return
	_travel = fposmod(_travel, length)
	var clear_width := minf(maxf(window_width, 0.0), length - 2.0 * _max_hitbox_radius - 1.0)
	var occupied_length := length - clear_width - 2.0 * _max_hitbox_radius
	var spacing := occupied_length / float(_objects.size())
	var first_distance := fposmod(window_start, 1.0) * length + clear_width + _max_hitbox_radius
	for index in _objects.size():
		var distance := fposmod(first_distance + (float(index) + 0.5) * spacing + _travel, length)
		_objects[index].global_position = path.point_at(distance, path_offset)

func _set_objects_active(active: bool) -> void:
	var should_collide := active and not Engine.is_editor_hint()
	if should_collide != _collision_active:
		_collision_active = should_collide
		for object in _objects:
			object.get_node("CollisionShape2D").set_deferred("disabled", not should_collide)
	for object in _objects:
		object.visible = active

func _rebuild_objects(ids: Array[StringName]) -> void:
	for object in _objects:
		if is_instance_valid(object):
			object.get_node("CollisionShape2D").set_deferred("disabled", true)
			object.queue_free()
	_objects.clear()
	_collision_active = false
	_max_hitbox_radius = 0.0
	if ids.is_empty():
		return
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	for index in maxi(object_count, 0):
		var id: StringName = ids[random.randi_range(0, ids.size() - 1)]
		var frame: int = int(_frames[String(id)])
		var object := OBJECT_SCENE.instantiate() as BeltObject
		object.name = "BeltObject_%02d" % index
		object.object_id = id
		add_child(object, false, Node.INTERNAL_MODE_BACK)
		var sprite := object.get_node("Sprite2D") as Sprite2D
		sprite.hframes = _columns
		sprite.vframes = _rows
		sprite.frame = frame
		sprite.scale = Vector2.ONE * object_scale
		var bounds: Rect2i = _bounds_by_frame[frame]
		var hitbox := object.get_node("CollisionShape2D") as CollisionShape2D
		var shape := RectangleShape2D.new()
		shape.size = Vector2(bounds.size) * hitbox_scale * object_scale
		hitbox.shape = shape
		hitbox.position = (Vector2(bounds.position) + Vector2(bounds.size) * 0.5 - Vector2(_cell_size) * 0.5) * object_scale
		hitbox.disabled = true
		object.rotation = random.randf_range(-PI, PI)
		_objects.append(object)
		_max_hitbox_radius = maxf(_max_hitbox_radius, shape.size.length() * 0.5)
