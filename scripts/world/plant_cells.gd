class_name PlantCells
extends Node3D
## Small plants in square cells. A cell is planted only when the camera comes
## near it, planned on another thread, so loading stays short.
## flowers.gd and undergrowth.gd say what grows where.

## How far these plants are drawn, metres.
@export var reach: float = 50.0
## Plants below hand height are drawn only this far, compared with the others.
@export_range(0.3, 1.0) var low_reach: float = 1.0
const LOW := Vector2(0.45, 0.17)  # widest and highest, metres
@export var cell_size: float = 32.0

var _shape: TerrainShape = TerrainShape.shared()
var _noise: Image = NoiseTextures.soft().get_image()
var _material := ShaderMaterial.new()
## The same for tiny plants, which shrink nearer to the eye.
var _low_material: ShaderMaterial
## One mesh per kind.
var _meshes: Array[ArrayMesh] = []
## Kinds that are big enough to throw a shadow.
var _shadow_kinds: Array[int] = []
## How much of each kind there is in spring, summer, autumn and winter, 0-1.
## Empty = all of them all year.
var _years: Array[Vector4] = []
## All planted plants: kind -> list of MultiMeshInstance3D.
var _planted: Dictionary[int, Array] = {}
var _row: int
## Cells that are being planned: cell number -> task number.
var _tasks: Dictionary = {}
## Planned cells: for each kind a list of places and a list of customs.
var _found: Array[Array] = []
var _started := PackedByteArray()


func _ready() -> void:
	_material.shader = preload("res://shaders/foliage.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"leaf_tex", Patterns.stack())
	_material.set_shader_parameter(&"tree_height", 5.0)
	_material.set_shader_parameter(&"dissolve_distance", 0.9)
	_material.set_shader_parameter(&"shrink_distance", reach)
	DrawnGround.use(_material, _shape)
	_row = int(TerrainShape.SIZE / cell_size)
	_found.resize(_row * _row)
	_started.resize(_row * _row)
	_meshes = _make_meshes()
	# Afterwards, because the kinds change the material.
	_low_material = _material.duplicate()
	_low_material.set_shader_parameter(&"shrink_distance", reach * low_reach)
	DrawnGround.use(_low_material, _shape)
	Season.changed.connect(_follow_season.unbind(1))


## How much of a kind there is in spring, summer, autumn and winter, 0-1, on
## ground of this height.
func _year_of(kind: int, _height: float) -> Vector4:
	return Vector4.ONE if _years.is_empty() else _years[kind]


## What of it shows now.
func _share_of(year: Vector4) -> float:
	return Season.pick(year.x, year.y, year.z, year.w)


func _follow_season() -> void:
	for kind: int in _planted:
		for instance: MultiMeshInstance3D in _planted[kind]:
			_show_share(instance, _year_of(kind, instance.position.y))


## Whole groups come and go, because neighbours stand next to each other in
## the list.
func _show_share(instance: MultiMeshInstance3D, year: Vector4) -> void:
	var count: int = ceili(instance.multimesh.instance_count * _share_of(year))
	instance.multimesh.visible_instance_count = count
	instance.visible = count > 0


func _exit_tree() -> void:
	for cell: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[cell])
	_tasks.clear()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not visible:
		return
	for cell: int in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[cell]):
			WorkerThreadPool.wait_for_task_completion(_tasks[cell])
			_tasks.erase(cell)
			_plant_cell(cell)
			break
	var at := Vector2(camera.global_position.x, camera.global_position.z)
	var here := Vector2i(floori(at.x / cell_size), floori(at.y / cell_size)) + Vector2i.ONE * (_row >> 1)
	var ring: int = ceili(reach / cell_size)
	for z: int in range(maxi(here.y - ring, 0), mini(here.y + ring + 1, _row)):
		for x: int in range(maxi(here.x - ring, 0), mini(here.x + ring + 1, _row)):
			var cell: int = z * _row + x
			if _started[cell] == 0:
				_started[cell] = 1
				_tasks[cell] = WorkerThreadPool.add_task(_plan.bind(cell))


## Runs on another thread; every cell has its own random numbers.
func _plan(cell: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 303 + cell * 13
	var found: Array = []
	for kind: int in _meshes.size():
		found.append([[] as Array[Transform3D], [] as Array[Color]])
	_fill_cell(_corner(cell), rng, found)
	_found[cell] = found


func _plant_cell(cell: int) -> void:
	var middle: Vector3 = _middle(cell)
	for kind: int in _meshes.size():
		var places: Array[Transform3D] = _found[cell][kind][0]
		if places.is_empty():
			continue
		var size: Vector3 = _meshes[kind].get_aabb().size
		var share: float = low_reach if maxf(size.x, size.z) < LOW.x and size.y < LOW.y else 1.0
		var instance: MultiMeshInstance3D = Planting.make(_meshes[kind], places, _found[cell][kind][1], middle, _material if share == 1.0 else _low_material)
		instance.visibility_range_end = reach * share + cell_size * 0.75
		if _shadow_kinds.has(kind):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_show_share(instance, _year_of(kind, middle.y))
		if not _planted.has(kind):
			_planted[kind] = []
		_planted[kind].append(instance)
		add_child(instance)
	_found[cell] = []


## North-west corner of a cell in the world.
func _corner(cell: int) -> Vector2:
	return Vector2(cell % _row - _row * 0.5, floorf(float(cell) / _row) - _row * 0.5) * cell_size


func _middle(cell: int) -> Vector3:
	return _shape.on_ground(_corner(cell) + Vector2.ONE * cell_size * 0.5)


func _add(found: Array, kind: int, place: Transform3D, custom: Color) -> void:
	(found[kind][0] as Array[Transform3D]).append(place)
	(found[kind][1] as Array[Color]).append(custom)


## Soft noise 0-1 for drifts of the same plant. x, y in steps of the image.
func _noise_at(x: float, y: float) -> float:
	return _noise.get_pixel(posmod(int(x), NoiseTextures.SIZE), posmod(int(y), NoiseTextures.SIZE)).r


## For the kinds of plants: one mesh each.
func _make_meshes() -> Array[ArrayMesh]:
	return []


## Finds places in one cell and hands them to _add().
func _fill_cell(_from: Vector2, _rng: RandomNumberGenerator, _into: Array) -> void:
	pass
