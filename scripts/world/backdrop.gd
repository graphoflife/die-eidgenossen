class_name Backdrop
extends Node3D
## The mountains around the playable land, made of square rings that get wider
## with distance, so the picture is equally fine everywhere. Only looked at.

## Each ring is this much wider than the one inside it.
@export var ring_growth: float = 1.016
## The famous summits stand between these distances and get finer rings, so
## that their skylines stay true.
@export var fine_growth: float = 1.008
@export var fine_from: float = 950.0
@export var fine_to: float = 3100.0
@export_group("Relief")
## Side of the pictures that hold gullies and ribs, near and wide.
@export var near_pixels: int = 2048
@export var wide_pixels: int = 1024

## Points along one ring; every fourth metre at the border of the land.
const RING_POINTS: int = 1024
const SECTORS: int = 16
const SHADER: Shader = preload("res://shaders/mountains.gdshader")
const RELIEF_SHADER: Shader = preload("res://shaders/mountain_relief.gdshader")
const STEPS_16_BIT: float = 65535.0

## Further out than this the relief gives the slopes, see mountains.gdshader.
const SMOOTH_REACH: float = 1100.0

var _shape: TerrainShape
var _material := ShaderMaterial.new()
var _rings: Array[PackedVector3Array] = []
var _ring_normals: Array[PackedVector3Array] = []
## Half the side of each ring. The first one reaches under the playable land
## and closes gaps there.
var _halves := PackedFloat32Array([TerrainShape.HALF - 24.0])
## The points of a ring with half a side of 1.
var _square := PackedVector2Array()


func _ready() -> void:
	_shape = TerrainShape.shared()
	_material.shader = SHADER
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"climb", _shape.climb())
	var land: RealLand = _shape.get(&"real_land")
	_build_rings(land != null)
	add_child(MountainLife.new())
	_material.set_shader_parameter(&"relief_share", 0.0 if land == null else 1.0)
	_material.set_shader_parameter(&"raised", 1.3 if land == null else land.lift * RealLand.SCALE)
	if land != null:
		_material.set_shader_parameter(&"near_reach", land.near_reach)
		_material.set_shader_parameter(&"wide_reach", land.reach)
	if land != null and DisplayServer.get_name() != "headless":
		_paint_relief(&"near_relief", land, land.near_texture, land.near_reach, land.near_step, near_pixels)
		_paint_relief(&"wide_relief", land, land.texture, land.reach, land.step, wide_pixels)


func _build_rings(has_relief: bool) -> void:
	for i: int in RING_POINTS + 1:
		var way: float = fposmod(i * 4.0 / RING_POINTS, 4.0)
		var t: float = fposmod(way, 1.0) * 2.0 - 1.0
		_square.append([Vector2(t, 1), Vector2(1, -t), Vector2(-t, -1), Vector2(-1, t)][int(way)])
	var smooth: int = 0
	var half: float = TerrainShape.HALF
	while half < _shape.far_reach() * ring_growth:
		_halves.append(half)
		smooth += 1 if half < SMOOTH_REACH or not has_relief else 0
		half *= fine_growth if half > fine_from and half < fine_to else ring_growth
	smooth += 2 if has_relief else 1
	var count: int = _halves.size()
	_rings.resize(count)
	_ring_normals.resize(count)
	# Kept on disk like the land itself: every start asks for the same mountains.
	var store: LandStore = LandStore.open(["backdrop", TerrainShape.place, WorldTime.year, TerrainShape.SIZE, _halves.size()])
	var points: PackedVector3Array = store.recall(&"rings", _compute_rings)
	store.close()
	for ring: int in count:
		_rings[ring] = points.slice(ring * (RING_POINTS + 1), (ring + 1) * (RING_POINTS + 1))
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_compute_ring_normals, smooth))
	var upwards := PackedVector3Array()
	upwards.resize(RING_POINTS + 1)
	upwards.fill(Vector3.UP)
	for ring: int in range(smooth, count):
		_ring_normals[ring] = upwards
	@warning_ignore("integer_division")
	var columns: int = RING_POINTS / SECTORS + 1
	var indices: PackedInt32Array = _grid_indices(columns, count)
	for sector: int in SECTORS:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var start: int = sector * (columns - 1)
		for ring: int in count:
			vertices.append_array(_rings[ring].slice(start, start + columns))
			normals.append_array(_ring_normals[ring].slice(start, start + columns))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = _material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	_rings.clear()
	_ring_normals.clear()


func _grid_indices(columns: int, rows: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for iz: int in rows - 1:
		for ix: int in columns - 1:
			var a: int = iz * columns + ix
			indices.append_array([a, a + 1, a + columns, a + 1, a + columns + 1, a + columns])
	return indices


func _compute_rings() -> PackedVector3Array:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_compute_ring, _halves.size()))
	var points := PackedVector3Array()
	for ring: PackedVector3Array in _rings:
		points.append_array(ring)
	return points


func _compute_ring(ring: int) -> void:
	var half: float = _halves[ring]
	var sunk: float = 40.0 if ring == 0 else 0.0
	var line := PackedVector3Array()
	for corner: Vector2 in _square:
		var at: Vector2 = corner * half
		line.append(Vector3(at.x, _shape.compute_height(at.x, at.y) - sunk, at.y))
	_rings[ring] = line


func _compute_ring_normals(ring: int) -> void:
	var inner: PackedVector3Array = _rings[maxi(ring - 1, 1)]
	var outer: PackedVector3Array = _rings[clampi(ring + 1, 2, _rings.size() - 1)]
	var line: PackedVector3Array = _rings[maxi(ring, 1)]
	var normals := PackedVector3Array()
	for i: int in RING_POINTS + 1:
		var along: Vector3 = line[(i + 1) % RING_POINTS] - line[posmod(i - 1, RING_POINTS)]
		normals.append((outer[i] - inner[i]).cross(along).normalized())
	_ring_normals[ring] = normals


## Lets the graphics card carve gullies into the real slopes, once, and keeps
## the picture. With mipmaps, so that far slopes never flicker.
func _paint_relief(id: StringName, land: RealLand, heights: Texture2D, reach: float, spacing: float, pixels: int) -> void:
	var material := ShaderMaterial.new()
	material.shader = RELIEF_SHADER
	material.set_shader_parameter(&"heights", heights)
	material.set_shader_parameter(&"reach", reach)
	material.set_shader_parameter(&"spacing", spacing)
	material.set_shader_parameter(&"metres_per_unit", STEPS_16_BIT * RealLand.UNIT * land.lift)
	material.set_shader_parameter(&"lowest", land.zero / (STEPS_16_BIT * RealLand.UNIT))
	var canvas := ColorRect.new()
	canvas.size = Vector2(pixels, pixels)
	canvas.material = material
	var view := SubViewport.new()
	view.size = Vector2i(pixels, pixels)
	view.disable_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(canvas)
	add_child(view)
	_material.set_shader_parameter(id, view.get_texture())
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	if image != null:
		image.generate_mipmaps()
		_material.set_shader_parameter(id, ImageTexture.create_from_image(image))
		view.queue_free()
