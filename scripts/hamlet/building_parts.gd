class_name BuildingParts
extends RefCounted
## Colours, material and shapes shared by all buildings.

const LOG := Color(0.205, 0.108, 0.050, 0.0)
const OLD_LOG := Color(0.225, 0.158, 0.100, 0.0)
const PLANK := Color(0.275, 0.158, 0.076, 0.0)
const DARK := Color(0.070, 0.042, 0.026, 0.0)
## Alpha 1 = mineral surface, 0 = wood grain (see building.gdshader).
const STONE := Color(0.290, 0.275, 0.240, 1.0)
const SHINGLE := Color(0.225, 0.165, 0.108, 0.0)
const PLASTER := Color(0.680, 0.610, 0.470, 1.0)
const CUT_WOOD := Color(0.430, 0.285, 0.140, 0.0)

static var _material: ShaderMaterial
static var _leaf_material: ShaderMaterial
static var _listens: bool = false
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func material() -> ShaderMaterial:
	Ahead.take(_lock)
	if _material == null:
		_material = _make_material()
	var found: ShaderMaterial = _material
	_lock.unlock()
	return found


## Apart from the lock: an error in here must not leave it taken for ever.
static func _make_material() -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = preload("res://shaders/building.gdshader")
	made.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	made.set_shader_parameter(&"pattern_tex", Patterns.stack())
	made.set_shader_parameter(&"closeup", 0.0 if Quality.level == &"low" else 1.0)
	if not _listens:  # the material is made anew in every place
		_listens = true
		Ahead.listen(Quality.changed, _apply_quality)
	return made


## What only shows from very close by is left out on low quality.
static func _apply_quality() -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"closeup", 0.0 if Quality.level == &"low" else 1.0)


## Leaves on houses: vines, herbs, flowers. They move with the wind.
static func leaf_material() -> ShaderMaterial:
	Ahead.take(_lock)
	if _leaf_material == null:
		_leaf_material = _make_leaf_material()
	var found: ShaderMaterial = _leaf_material
	_lock.unlock()
	return found


static func _make_leaf_material() -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = preload("res://shaders/foliage.gdshader")
	made.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	made.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	made.set_shader_parameter(&"pattern_tex", Patterns.stack())
	# Held by a wall, so the whole does not bend like a tree.
	made.set_shader_parameter(&"tree_height", 400.0)
	made.set_shader_parameter(&"draws_back", 0.0)
	return made


## The leaf shader needs instance data, which only a MultiMesh carries.
static func leaf_instance(mesh: Mesh, at: Vector3, reach: float) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = 1
	multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	multimesh.set_instance_custom_data(0, Color(1.0, 1.0, 0.3, 0.0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = leaf_material()
	instance.position = at
	instance.visibility_range_end = reach
	return instance


## Called when the hamlet leaves, so nothing is left over at the end.
static func forget() -> void:
	_material = null
	_leaf_material = null


static func shade(color: Color, rng: RandomNumberGenerator, spread: float = 0.25) -> Color:
	var result: Color = color * rng.randf_range(1.0 - spread, 1.0 + spread)
	result.a = color.a
	return result


static func add_mesh(parent: Node3D, sketch: MeshSketch) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = sketch.commit()
	instance.material_override = material()
	parent.add_child(instance)
	return instance


## Relief that throws no shadow and vanishes beyond `reach`.
static func add_fine(parent: Node3D, sketch: MeshSketch, reach: float) -> void:
	if sketch.is_empty():
		return
	var instance: MeshInstance3D = add_mesh(parent, sketch)
	instance.visibility_range_end = reach
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func add_box(body: StaticBody3D, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, center)
	body.add_child(shape)


## Foot of field stones and mortar under a building. It goes down to the ground
## on every side, however steep the slope. `size` = its outline in local x and z,
## top = its upper edge. The building must already stand in the tree.
static func build_foundation(building: Node3D, sketch: MeshSketch, size: Vector2, top: float, rng: RandomNumberGenerator, color := STONE) -> void:
	const PIECE: float = 1.6
	const DEEPER: float = 0.35
	var shape: TerrainShape = TerrainShape.shared()
	var lime := Color(0.250, 0.225, 0.180, 1.0)
	var stands: Transform3D = Ahead.placed(building)
	for side: int in 4:
		var turn := Basis(Vector3.UP, [0.0, PI, -PI * 0.5, PI * 0.5][side])
		var wide: float = size.x if side < 2 else size.y
		var out: float = (size.y if side < 2 else size.x) * 0.5
		var parts: int = maxi(roundi(wide / PIECE), 1)
		var lows := PackedFloat32Array()
		for i: int in parts + 1:
			var at: Vector3 = turn * Vector3((float(i) / parts - 0.5) * wide, 0, out + 0.1)
			var world: Vector3 = stands * at
			lows.append(minf(shape.height_at(world.x, world.z) - stands.origin.y - DEEPER, top - 0.3))
		for i: int in parts:
			var part := Transform3D(turn, turn * Vector3((float(i) / parts - 0.5) * wide, 0, out))
			sketch.quad(part * Vector3(0, lows[i] - 0.5, 0), part * Vector3(0, top, 0), part * Vector3(wide / parts, top, 0), part * Vector3(wide / parts, lows[i + 1] - 0.5, 0), lime)
		# Courses run through over the whole side.
		var frame := Transform3D(turn, turn * Vector3(-wide * 0.5 - 0.03, 0, out))
		StoneWork.courses(sketch, frame, wide + 0.06, Vector2(lows[0], lows[parts]), Vector2(top + 0.01, top + 0.01), rng, color, 0.24, 0.055)
	sketch.quad(Vector3(-size.x * 0.5, top, -size.y * 0.5), Vector3(size.x * 0.5, top, -size.y * 0.5), Vector3(size.x * 0.5, top, size.y * 0.5), Vector3(-size.x * 0.5, top, size.y * 0.5), color)


## Low roof of split boards, held down by poles and stones. Ridge along z.
## sag = how far the middle of the ridge has sunk with age; snow = collects
## where snow can lie, see roof_snow.gd; fine = gets the single boards.
static func weighted_roof(sketch: MeshSketch, width: float, depth: float, top: float, rise: float,
		eaves: float, gable_overhang: float, rng: RandomNumberGenerator, sag: float = 0.0, snow: MeshSketch = null, fine: MeshSketch = null) -> void:
	var run: float = width * 0.5
	var slope: float = atan2(rise, run)
	var slant: float = run / cos(slope) + eaves
	var long: float = depth + gable_overhang * 2.0
	var ridge := Vector3(0, top + rise + 0.1, 0)
	var boards := Shingles.new(sketch, snow, rng, fine)
	boards.course = 0.52
	boards.sag = sag
	boards.draw(ridge, Basis.IDENTITY, slope, slant, long)
	var sunk := func(z: float, along: float) -> Vector3:
		return Vector3.DOWN * sag * (1.0 - pow(2.0 * z / long, 2.0)) * (1.0 - 0.6 * along / slant)
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, -side * slope)
		var down: Vector3 = turn * Vector3(side, 0, 0)
		var up: Vector3 = turn * Vector3.UP
		for along: float in [slant * 0.32, slant * 0.82]:
			var shift: float = 0.0
			for part: int in 4:
				# Poles as they grew: a little crooked.
				var next: float = rng.randf_range(-0.05, 0.05)
				var a: float = (part / 4.0 - 0.5) * (long - 0.2)
				var b: float = ((part + 1) / 4.0 - 0.5) * (long - 0.2)
				sketch.stick(ridge + down * (along + shift) + up * 0.15 + Vector3(0, 0, a) + sunk.call(a, along), ridge + down * (along + next) + up * 0.15 + Vector3(0, 0, b) + sunk.call(b, along),
						0.062, 0.058, 6, shade(OLD_LOG, rng, 0.08), part == 0 or part == 3)
				shift = next
			var stones: int = int(depth / 1.3)
			for k: int in stones:
				var z: float = lerpf(-depth * 0.5, depth * 0.5, k / float(stones - 1)) + rng.randf_range(-0.35, 0.35)
				var size: float = rng.randf_range(0.22, 0.38)
				StoneWork.boulder(sketch, Transform3D(turn * Basis(Vector3.UP, rng.randf() * TAU), ridge + down * (along - 0.06 - size * 0.45) + up * (0.06 + size * 0.28) + Vector3(0, 0, z) + sunk.call(z, along)),
						Vector3(size * 1.35, size * 0.72, size), rng, StoneWork.tone(STONE, rng, 0.2))
