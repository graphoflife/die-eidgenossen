class_name TreeKinds
extends RefCounted
## All kinds of trees: their meshes, material and data for the shader. Each
## mesh is built once and shared. forest.gd plants thousands; for single trees
## in gardens and squares use plant().

## Mesh from afar, number in plant_seasons.gdshaderinc, brightness, warmth.
const KINDS: Dictionary = {
	spruce = ["conifer", 0, 1.0, 1.0], forest_spruce = ["tall_conifer", 0, 1.0, 1.0], fir = ["fir", 0, 0.94, 0.94], young = ["conifer", 0, 1.0, 1.0],
	beech = ["beech", 1, 1.0, 1.0], maple = ["maple", 2, 1.0, 1.0], alder = ["alder", 3, 1.0, 1.0], willow = ["willow", 4, 1.0, 1.0],
	cherry = ["cherry", 5, 1.0, 1.0], pear = ["pear", 6, 1.0, 1.0], apple = ["apple", 7, 1.0, 1.0], birch = ["birch", 8, 1.0, 1.0],
	oak = ["oak", 16, 1.0, 1.0], ash = ["ash", 17, 1.0, 1.0], lime_tree = ["lime_tree", 18, 1.0, 1.0], chestnut = ["beech", 18, 0.90, 1.0], grey_alder = ["alder", 3, 1.12, 0.94], larch = ["larch", 19, 1.0, 1.0], hazel = ["maple", 9, 1.0, 1.0],
}
const FAR: Array[String] = ["conifer", "tall_conifer", "beech", "maple", "alder", "willow", "fir", "birch", "ash", "larch", "oak", "lime_tree", "cherry", "apple", "pear",
	"tiny_conifer", "tiny_fir", "tiny_larch", "tiny_beech", "tiny_ash", "shade_conifer", "shade_beech"]
const TRUNK_RADIUS: float = 0.32
## Leafy trees that are loose and airy on a slope far away; the others are round.
const AIRY: Array[String] = ["birch", "ash", "alder", "grey_alder", "willow"]

## By kind; painted ones have a star behind the name, see _called().
static var _near: Dictionary = {}
static var _far: Dictionary = {}
## Points of the near meshes, for trees that are cut. Asking the graphics card is slow.
static var _near_arrays: Dictionary[String, Array] = {}
## One for each look, see PlantStyle.
static var _materials: Dictionary[bool, ShaderMaterial] = {}
static var _shadow_material: ShaderMaterial
static var _lock := Mutex.new()
## Held while all trees are drawn; the threads that draw never ask for it.
static var _drawing := Mutex.new()


static func near(kind: String) -> ArrayMesh:
	_build()
	return _near[_called(kind)]


## Both looks can be in use for a moment, while one travels from place to place.
static func _called(id: String) -> String:
	return id + "*" if PlantStyle.painted() else id


static func near_arrays(kind: String) -> Array:
	_lock.lock()
	var known: Array = _near_arrays.get(_called(kind), [])
	_lock.unlock()
	if not known.is_empty():
		return known
	# Read back from the renderer, so not under the lock. Twice does no harm.
	var fresh: Array = near(kind).surface_get_arrays(0)
	if not fresh.is_empty():
		_lock.lock()
		_near_arrays[_called(kind)] = fresh
		_lock.unlock()
	return fresh


static func far(group: String) -> ArrayMesh:
	_build()
	return _far[_called(group)]


static func is_leafy(kind: String) -> bool:
	return LeafTrees.KINDS.has(kind)


static func far_scale(kind: String) -> Vector3:
	return LeafTrees.far_scale(kind) if is_leafy(kind) else Vector3.ONE


## All trees cast the shadow of two simple shapes: far cheaper than their own.
static func shadow_group(kind: String) -> String:
	return "shade_beech" if is_leafy(kind) else "shade_conifer"


static func shadow_scale(kind: String) -> Vector3:
	return LeafTrees.far_scale(kind, "beech") if is_leafy(kind) else far_scale(kind)


## On slopes hundreds of metres away: pointed, broad, round or loose.
static func tiny_group(kind: String) -> String:
	if is_leafy(kind):
		return "tiny_ash" if kind in AIRY else "tiny_beech"
	return "tiny_" + kind if kind in ["fir", "larch"] else "tiny_conifer"


static func tiny_scale(kind: String) -> Vector3:
	return LeafTrees.far_scale(kind, "ash" if kind in AIRY else "beech") if is_leafy(kind) else far_scale(kind)


## Brightness, warmth, random number and kind, as the shader wants them.
static func custom(kind: String, rng: RandomNumberGenerator) -> Color:
	var about: Array = KINDS[kind]
	return Color(rng.randf_range(0.80, 1.18) * float(about[2]), rng.randf_range(0.86, 1.14) * float(about[3]), rng.randf(), about[1])


static func material() -> ShaderMaterial:
	Ahead.take(_lock)
	var painted: bool = PlantStyle.painted()
	if not _materials.has(painted):
		_materials[painted] = _make_material()
	var found: ShaderMaterial = _materials[painted]
	_lock.unlock()
	return found


## Apart from the lock: an error in here must not leave it taken for ever.
static func _make_material() -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = preload("res://shaders/foliage.gdshader")
	made.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	made.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	made.set_shader_parameter(&"pattern_tex", Patterns.stack())
	made.set_shader_parameter(&"painted_look", 1.0 if PlantStyle.painted() else 0.0)
	made.set_shader_parameter(&"leaf_tex", Patterns.stack())
	return made


## For meshes that are never seen, only their shadow.
static func shadow_material() -> ShaderMaterial:
	Ahead.take(_lock)
	if _shadow_material == null:
		_shadow_material = _make_shadow_material()
	var found: ShaderMaterial = _shadow_material
	_lock.unlock()
	return found


static func _make_shadow_material() -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = preload("res://shaders/tree_shadow.gdshader")
	made.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	made.set_shader_parameter(&"leaf_tex", Patterns.stack())
	return made


## Plants single trees and gives them a trunk to bump into. spots = where the
## trunks leave the ground, in the space of `parent` (which must not be turned
## or scaled). Kinds: see KINDS. size 1 = as tall as in LeafTrees.KINDS.
static func plant(parent: Node3D, kind: String, spots: PackedVector3Array, size: float = 1.0) -> void:
	if spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spots[0]) + hash(kind)
	var middle := Vector3.ZERO
	for spot: Vector3 in spots:
		middle += spot / spots.size()
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	var body := StaticBody3D.new()
	var trunk := CapsuleShape3D.new()
	trunk.radius = TRUNK_RADIUS * size
	trunk.height = 5.0
	for spot: Vector3 in spots:
		var tall: float = size * rng.randf_range(0.88, 1.14)
		var turn := Basis.from_euler(Vector3(rng.randfn(0.0, 0.03), rng.randf() * TAU, rng.randfn(0.0, 0.03)))
		places.append(Transform3D(turn.scaled_local(Vector3(tall * rng.randf_range(0.92, 1.1), tall, tall)), spot))
		customs.append(custom(kind, rng))
		var collision := CollisionShape3D.new()
		collision.shape = trunk
		collision.position = spot + Vector3.UP * 2.0
		body.add_child(collision)
	parent.add_child(body)
	for instance: MultiMeshInstance3D in instances(kind, places, customs, middle):
		parent.add_child(instance)


## Detailed trees, the simple trees beyond them and the shadow of both.
static func instances(kind: String, places: Array[Transform3D], customs: Array[Color], middle: Vector3) -> Array[MultiMeshInstance3D]:
	var simple: Array[Transform3D] = []
	var shaded: Array[Transform3D] = []
	for place: Transform3D in places:
		simple.append(place.scaled_local(far_scale(kind)))
		shaded.append(place.scaled_local(shadow_scale(kind)))
	var detailed: MultiMeshInstance3D = Planting.make(near(kind), places, customs, middle, material())
	detailed.visibility_range_end = Quality.values.tree_detail
	var beyond: MultiMeshInstance3D = Planting.make(far(KINDS[kind][0]), simple, customs, middle, material())
	beyond.visibility_range_begin = Quality.values.tree_detail
	var shadow: MultiMeshInstance3D = Planting.make(far(shadow_group(kind)), shaded, customs, middle, shadow_material())
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return [detailed, beyond, shadow]


## Called when the world leaves, so nothing is left over at the end.
static func forget() -> void:
	_near.clear()
	_far.clear()
	_near_arrays.clear()
	_materials.clear()
	_shadow_material = null


## All meshes at once on several processor cores.
static func _build() -> void:
	_drawing.lock()
	if not _near.has(_called(KINDS.keys()[0])):
		_draw_all()
	_drawing.unlock()


static func _draw_all() -> void:
	var kinds: Array = KINDS.keys()
	var meshes: Array[ArrayMesh] = []
	meshes.resize(kinds.size() + FAR.size())
	var task: int = WorkerThreadPool.add_group_task(func(i: int) -> void:
		meshes[i] = _make(kinds[i] if i < kinds.size() else FAR[i - kinds.size()], i >= kinds.size()), meshes.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i: int in FAR.size():
		_far[_called(FAR[i])] = meshes[kinds.size() + i]
	for i: int in kinds.size():
		_near[_called(kinds[i])] = meshes[i]


static func _make(id: String, simple: bool) -> ArrayMesh:
	if not simple:
		return LeafTrees.near(id) if is_leafy(id) else TreeMeshes.conifer(id)
	match id:
		"conifer": return TreeMeshes.spruce_far(0.7)
		"fir", "larch": return TreeMeshes.plates_far(id)
		"tall_conifer": return TreeMeshes.spruce_far(4.0)
		"tiny_conifer": return TreeMeshes.spruce_far(0.7, 5)
		"tiny_fir": return TreeMeshes.plates_far("fir", 5, 5)
		"tiny_larch": return TreeMeshes.plates_far("larch", 5, 5)
		"tiny_beech": return LeafTrees.tiny()
		"tiny_ash": return LeafTrees.tiny(10, 3.1, "ash")
		"shade_conifer": return TreeMeshes.spruce_far(0.7, 6, 0.32 if PlantStyle.painted() else 0.0)
		"shade_beech": return LeafTrees.tiny(28, 2.5)
	return LeafTrees.far(id)
