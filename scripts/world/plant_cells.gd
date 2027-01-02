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
## A frame spends no more than this on putting planned plants up, milliseconds.
@export var time_per_frame: float = 0.7
## The same when the camera has jumped and everything is missing.
@export var time_after_jump: float = 8.0

var _shape: TerrainShape = TerrainShape.shared()
var _noise: Image = NoiseTextures.soft_image()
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
## The same as numbers for a MultiMesh, one list for each kind.
var _numbers: Array[Array] = []
## Kinds of planned cells that still have to be put up: Vector2i(cell, kind).
var _waiting: Array[Vector2i] = []
var _seen_from := Vector2.INF
var _hurry: bool = true
var _started := PackedByteArray()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_material.shader = preload("res://shaders/foliage.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"leaf_tex", Patterns.stack())
	_material.set_shader_parameter(&"tree_height", 5.0)
	_material.set_shader_parameter(&"shrink_distance", reach)
	DrawnGround.use(_material, _shape)
	add_to_group(&"plant_cells")
	add_to_group(NewGrowth.GROUP)
	_row = int(TerrainShape.SIZE / cell_size)
	_found.resize(_row * _row)
	_numbers.resize(_row * _row)
	_started.resize(_row * _row)
	_meshes = _make_meshes()
	# Afterwards, because the kinds change the material.
	_low_material = _material.duplicate()
	_low_material.set_shader_parameter(&"shrink_distance", reach * low_reach)
	DrawnGround.use(_low_material, _shape)
	Ahead.listen(Season.changed, _follow_season.unbind(1))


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


## No other core works for this part any more, so it can go without waiting.
func is_idle() -> bool:
	return _tasks.values().all(WorkerThreadPool.is_task_completed)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		lay_around(camera.global_position)


## eye: in the numbers of this land. Also while the place still sleeps, see NewGrowth.
func lay_around(eye: Vector3) -> void:
	if not visible:
		return
	var at := Vector2(eye.x, eye.z)
	var passes: bool = Passing.is_on(get_tree()) or not can_process()
	if at.distance_to(_seen_from) > cell_size and not passes:
		_hurry = true
	_seen_from = at
	for cell: int in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[cell]):
			WorkerThreadPool.wait_for_task_completion(_tasks[cell])
			_tasks.erase(cell)
			_begin_cell(cell)
			for kind: int in _meshes.size():
				if not (_numbers[cell][kind] as PackedFloat32Array).is_empty():
					_waiting.append(Vector2i(cell, kind))
			_found[cell] = []
			if not _hurry:
				break
	_put_up(time_after_jump if _hurry else time_per_frame)
	# From high above none of them can be seen.
	if eye.y - _shape.height_at(at.x, at.y) > reach * (0.6 if passes else 1.5):
		return
	var here := Vector2i(floori(at.x / cell_size), floori(at.y / cell_size)) + Vector2i.ONE * (_row >> 1)
	var ring: int = ceili(reach / cell_size)
	for z: int in range(maxi(here.y - ring, 0), mini(here.y + ring + 1, _row)):
		for x: int in range(maxi(here.x - ring, 0), mini(here.x + ring + 1, _row)):
			var cell: int = z * _row + x
			if _started[cell] == 0:
				_started[cell] = 1
				_tasks[cell] = WorkerThreadPool.add_task(_plan.bind(cell))
	# Only now, because a jump has just handed out new cells.
	_hurry = _hurry and is_growing()


## True while plants around the camera are still missing.
func is_growing() -> bool:
	return not (_waiting.is_empty() and _tasks.is_empty())


## See NewGrowth.
func grow_to(metres: float) -> void:
	_material.set_shader_parameter(&"shrink_distance", minf(reach, metres))
	_low_material.set_shader_parameter(&"shrink_distance", minf(reach * low_reach, metres))


func grows_until() -> float:
	return reach


## Have the first cells been put up?
func stands_ready() -> bool:
	return _seen_from != Vector2.INF and not is_growing()


## Runs on another thread; every cell has its own random numbers.
func _plan(cell: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _dice_of(cell)
	var found: Array = []
	for kind: int in _meshes.size():
		found.append([[] as Array[Transform3D], [] as Array[Color]])
	_fill_cell(_corner(cell), rng, found)
	_found[cell] = found
	_prepare(cell, found)


## Open places overlap: there a cell has the dice of its spot in the country, and the same plants whichever place it lies in.
func _dice_of(cell: int) -> int:
	if not _shape is OpenShape:
		return 303 + cell * 13
	return hash(Vector2i(((_corner(cell) + (_shape as TrueShape).pattern_zero()) / cell_size).round())) + 303


## Also on the other thread: all that takes long and draws nothing yet.
func _prepare(cell: int, found: Array) -> void:
	var middle: Vector3 = _middle(cell)
	var numbers: Array = []
	for kind: Array in found:
		numbers.append(Planting.numbers(kind[0], kind[1], middle))
	_numbers[cell] = numbers


## Back on the main thread, before the plants of a cell are put up.
func _begin_cell(_cell: int) -> void:
	pass


## A few kinds in every frame, so that no frame takes long.
func _put_up(milliseconds: float) -> void:
	var end: int = Time.get_ticks_usec() + int(milliseconds * 1000.0)
	while not _waiting.is_empty() and Time.get_ticks_usec() < end:
		var next: Vector2i = _waiting.pop_back()
		_plant_kind(next.x, next.y)


## A planned cell at once.
func _plant_cell(cell: int) -> void:
	_begin_cell(cell)
	for kind: int in _meshes.size():
		if not (_numbers[cell][kind] as PackedFloat32Array).is_empty():
			_plant_kind(cell, kind)
	_found[cell] = []


func _plant_kind(cell: int, kind: int) -> void:
	var middle: Vector3 = _middle(cell)
	var size: Vector3 = _meshes[kind].get_aabb().size
	var share: float = low_reach if maxf(size.x, size.z) < LOW.x and size.y < LOW.y else 1.0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = Planting.fill(_meshes[kind], _numbers[cell][kind])
	_numbers[cell][kind] = PackedFloat32Array()
	instance.material_override = _material if share == 1.0 else _low_material
	instance.position = middle
	instance.visibility_range_end = reach * share + cell_size * 0.75
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadow_kinds.has(kind) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_show_share(instance, _year_of(kind, middle.y))
	(_planted.get_or_add(kind, []) as Array).append(instance)
	add_child(instance)


## North-west corner of a cell in the world.
func _corner(cell: int) -> Vector2:
	return Vector2(cell % _row - _row * 0.5, floorf(float(cell) / _row) - _row * 0.5) * cell_size


func _middle(cell: int) -> Vector3:
	return _shape.on_ground(_corner(cell) + Vector2.ONE * cell_size * 0.5)


func _add(found: Array, kind: int, place: Transform3D, custom: Color) -> void:
	(found[kind][0] as Array[Transform3D]).append(place)
	(found[kind][1] as Array[Color]).append(custom)


## Where drifts of the same plant are counted from, metres: see _dice_of().
func _drift_zero() -> Vector2:
	return (_shape as TrueShape).pattern_zero() if _shape is OpenShape else Vector2.ZERO


## Soft noise 0-1 for drifts of the same plant. x, y in steps of the image.
func _noise_at(x: float, y: float) -> float:
	return _noise.get_pixel(posmod(int(x), NoiseTextures.SIZE), posmod(int(y), NoiseTextures.SIZE)).r


## For the kinds of plants: one mesh each.
func _make_meshes() -> Array[ArrayMesh]:
	return []


## Finds places in one cell and hands them to _add().
func _fill_cell(_from: Vector2, _rng: RandomNumberGenerator, _into: Array) -> void:
	pass
