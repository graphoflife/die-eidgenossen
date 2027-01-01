class_name TreeKinds
extends RefCounted
## All kinds of trees: their meshes, material and data for the shader. Each
## mesh is built once and shared. forest.gd plants thousands; for single trees
## in gardens and squares use plant().

## Mesh from afar, number in plant_seasons.gdshaderinc, brightness, warmth.
const KINDS: Dictionary = {
	spruce = ["conifer", 0, 1.0, 1.0], forest_spruce = ["tall_conifer", 0, 1.0, 1.0], fir = ["fir", 0, 0.94, 0.94], young = ["young", 0, 1.0, 1.0],
	beech = ["beech", 1, 1.0, 1.0], maple = ["maple", 2, 1.0, 1.0], alder = ["alder", 3, 1.0, 1.0], willow = ["willow", 4, 1.0, 1.0],
	cherry = ["cherry", 5, 1.0, 1.0], pear = ["pear", 6, 1.0, 1.0], apple = ["apple", 7, 1.0, 1.0], birch = ["birch", 8, 1.0, 1.0],
	oak = ["oak", 16, 1.0, 1.0], ash = ["ash", 17, 1.0, 1.0], lime_tree = ["lime_tree", 18, 1.0, 1.0], chestnut = ["chestnut", 18, 0.90, 1.0], grey_alder = ["grey_alder", 3, 1.12, 0.94], larch = ["larch", 19, 1.0, 1.0], hazel = ["hazel", 9, 1.0, 1.0],
}
const FAR: Array[String] = ["conifer", "tall_conifer", "beech", "maple", "alder", "willow", "fir", "birch", "ash", "larch", "oak", "lime_tree", "cherry", "apple", "pear", "chestnut", "grey_alder", "hazel", "young",
	"tiny_conifer", "tiny_fir", "tiny_larch", "tiny_beech", "tiny_ash", "tiny_hazel", "shade_conifer", "shade_beech", "flown_beech"]
## The shapes of a tree by distance, in this order: near, simple, tiny.
enum Shape {NEAR, SIMPLE, TINY}
## A tree has its near shape up to this share of `tree_detail` (quality.gd), and the change
## to the simple one begins at this share of that. The same
## for the change to the tiny one, which ends at `tiny_distance`, metres.
const NEAR_SHARE: float = 0.35
const CHANGE_FROM: float = 0.5
const TINY_FROM: float = 0.68
## The shared tiny crown is a little too narrow for these painted ones.
const TINY_FULLER: Dictionary[String, float] = {oak = 1.10, lime_tree = 1.12, willow = 1.14}
## Whatever is shown by distance is in this group, so that another quality reaches it.
const BY_DISTANCE: StringName = &"trees_by_distance"
const TRUNK_RADIUS: float = 0.32
## Leafy trees that are loose and airy on a slope far away; the others are round.
const AIRY: Array[String] = ["birch", "ash", "alder", "grey_alder", "willow"]

## By kind; painted ones have a star behind the name, see _called().
static var _near: Dictionary = {}
static var _far: Dictionary = {}
## One for each look, see PlantStyle.
static var _materials: Dictionary[bool, ShaderMaterial] = {}
static var tiny_distance: float = 115.0
static var _lasting: Dictionary[bool, ShaderMaterial] = {}
static var _shadow_material: ShaderMaterial
static var _lock := Mutex.new()
## Held while all trees are drawn; the threads that draw never ask for it.
static var _drawing := Mutex.new()


static func near(kind: String) -> ArrayMesh:
	_build()
	return _near[_called(kind)]


## Both looks can be in use for a moment, while one travels from place to place.
static func _called(id: String) -> String:
	return id + "*" if PlantStyle.trees_painted() else id


## The points of a near mesh, for trees that are cut. They come from the drawing, not
## back from the renderer: that is slow, and without a window it can lose a mesh.
static func near_arrays(kind: String) -> Array:
	return near(kind).get_meta(PlantSketch.POINTS)


static func far(group: String) -> ArrayMesh:
	_build()
	return _far[_called(group)]


static func is_leafy(kind: String) -> bool:
	return LeafTrees.KINDS.has(kind)


## All trees cast the shadow of two simple shapes: far cheaper than their own.
static func shadow_group(kind: String) -> String:
	return "shade_beech" if is_leafy(kind) else "shade_conifer"


static func shadow_scale(kind: String) -> Vector3:
	return LeafTrees.far_scale(kind, "beech") if is_leafy(kind) else Vector3.ONE


## On slopes hundreds of metres away: pointed, broad, round or loose.
static func tiny_group(kind: String) -> String:
	# A bush has leaves down to the ground.
	if kind == "hazel":
		return "tiny_hazel"
	if is_leafy(kind):
		return "tiny_ash" if kind in AIRY else "tiny_beech"
	return "tiny_" + kind if kind in ["fir", "larch"] else "tiny_conifer"


static func tiny_scale(kind: String) -> Vector3:
	var fuller: float = TINY_FULLER.get(kind, 1.0) if PlantStyle.trees_painted() else 1.0
	return Vector3(fuller, 1.0, fuller) * LeafTrees.far_scale(kind, "hazel" if kind == "hazel" else "ash" if kind in AIRY else "beech") if is_leafy(kind) else Vector3.ONE


## Brightness, warmth, random number and kind, as the shader wants them.
static func custom(kind: String, rng: RandomNumberGenerator) -> Color:
	var about: Array = KINDS[kind]
	return Color(rng.randf_range(0.80, 1.18) * float(about[2]), rng.randf_range(0.86, 1.14) * float(about[3]), rng.randf(), about[1])


static func material() -> ShaderMaterial:
	Ahead.take(_lock)
	var painted: bool = PlantStyle.trees_painted()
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
	made.set_shader_parameter(&"painted_look", 1.0 if PlantStyle.trees_painted() else 0.0)
	made.set_shader_parameter(&"leaf_tex", Patterns.stack())
	made.set_shader_parameter(&"near_until", near_until())
	made.set_shader_parameter(&"far_until", far_until())
	return made


## For a tree that is shown in one shape alone, at any distance. A near one stays whole,
## a tiny one is full from the start. Once per look, as the usual one.
static func lasting_material() -> ShaderMaterial:
	var usual: ShaderMaterial = material()
	Ahead.take(_lock)
	var painted: bool = PlantStyle.trees_painted()
	if not _lasting.has(painted):
		_lasting[painted] = usual.duplicate()
		show_always(_lasting[painted], Shape.NEAR)
	var found: ShaderMaterial = _lasting[painted]
	_lock.unlock()
	return found


static func show_always(made: ShaderMaterial, shape: Shape) -> void:
	const NEVER := Vector2(1e6, 2e6)
	const PAST := Vector2(-2.0, -1.0)
	made.set_shader_parameter(&"near_until", NEVER if shape == Shape.NEAR else PAST)
	made.set_shader_parameter(&"far_until", PAST if shape == Shape.TINY else NEVER)


## Between these distances every tree changes from near to simple, metres.
static func near_until() -> Vector2:
	var end: float = float(Quality.values.tree_detail) * NEAR_SHARE
	return Vector2(end * CHANGE_FROM, end)


static func far_until() -> Vector2:
	return Vector2(tiny_distance * TINY_FROM, tiny_distance)


## Places with a wide view over woods let their trees become tiny earlier.
static func set_tiny_distance(distance: float) -> void:
	tiny_distance = distance
	_tell_materials()


static func _tell_materials() -> void:
	for made: ShaderMaterial in _materials.values():
		made.set_shader_parameter(&"near_until", near_until())
		made.set_shader_parameter(&"far_until", far_until())


## Do near and simple crowns have the same bunches? Else one grows out of the other.
static func is_same_tree(kind: String) -> bool:
	return PlantStyle.trees_painted() and is_leafy(kind)


## Shows one shape of a group of trees only where it can be seen. spread = the furthest
## tree from the middle of the box of the instance.
static func show_by_distance(instance: GeometryInstance3D, shape: Shape, same: bool, spread: float) -> void:
	instance.set_meta(BY_DISTANCE, [shape, same, spread])
	instance.add_to_group(BY_DISTANCE)
	_set_reach(instance)


static func _set_reach(instance: GeometryInstance3D) -> void:
	var how: Array = instance.get_meta(BY_DISTANCE)
	var spread: float = how[2]
	var begin: float = 0.0
	var end: float = 0.0
	match how[0]:
		Shape.NEAR:
			end = near_until().y + spread
		Shape.SIMPLE:
			begin = maxf((near_until().y if how[1] else near_until().x) - spread, 0.0)
			end = far_until().y + spread
		Shape.TINY:
			begin = maxf(far_until().x - spread, 0.0)
	instance.visibility_range_begin = begin
	instance.visibility_range_end = end


## After another quality was chosen.
static func apply_quality(tree: SceneTree) -> void:
	_tell_materials()
	for instance: Node in tree.get_nodes_in_group(BY_DISTANCE):
		_set_reach(instance as GeometryInstance3D)


## The box that all shapes of a group share, around `middle`, and how far its trees stand from the middle of it.
static func box_of(places: Array[Transform3D], middle: Vector3) -> AABB:
	var box := AABB(places[0].origin - middle, Vector3.ZERO)
	for place: Transform3D in places:
		var wide: float = 7.0 * place.basis.get_scale().x
		box = box.expand(place.origin - middle - Vector3(wide, 1.0, wide)).expand(place.origin - middle + Vector3(wide, 17.0 * place.basis.get_scale().y, wide))
	return box


static func spread_of(places: Array[Transform3D], middle: Vector3, box: AABB) -> float:
	var furthest: float = 0.0
	for place: Transform3D in places:
		furthest = maxf(furthest, (place.origin - middle).distance_to(box.get_center()))
	return furthest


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


## Detailed trees, the simple and the tiny ones beyond them and the shadow of all.
static func instances(kind: String, places: Array[Transform3D], customs: Array[Color], middle: Vector3) -> Array[MultiMeshInstance3D]:
	var tiny: Array[Transform3D] = []
	var shaded: Array[Transform3D] = []
	for place: Transform3D in places:
		tiny.append(place.scaled_local(tiny_scale(kind)))
		shaded.append(place.scaled_local(shadow_scale(kind)))
	var box: AABB = box_of(places, middle)
	var spread: float = spread_of(places, middle, box)
	var made: Array[MultiMeshInstance3D] = [Planting.make(near(kind), places, customs, middle, material()), Planting.make(far(KINDS[kind][0]), places, customs, middle, material()),
			Planting.make(far(tiny_group(kind)), tiny, customs, middle, material())]
	for shape: int in made.size():
		made[shape].custom_aabb = box
		show_by_distance(made[shape], shape as Shape, is_same_tree(kind), spread)
	made.append(Planting.make(far(shadow_group(kind)), shaded, customs, middle, shadow_material()))
	made[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return made


## Called when the world leaves, so nothing is left over at the end.
static func forget() -> void:
	_near.clear()
	_far.clear()
	_materials.clear()
	_lasting.clear()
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
	Ahead.share_out(func(i: int) -> void:
		meshes[i] = _make(kinds[i] if i < kinds.size() else FAR[i - kinds.size()], i >= kinds.size()), meshes.size())
	for i: int in FAR.size():
		_far[_called(FAR[i])] = meshes[kinds.size() + i]
	for i: int in kinds.size():
		_near[_called(kinds[i])] = meshes[i]


static func _make(id: String, simple: bool) -> ArrayMesh:
	if not simple:
		return LeafTrees.near(id) if is_leafy(id) else TreeMeshes.conifer(id)
	match id:
		"conifer": return TreeMeshes.spruce_far(0.7)
		"young": return TreeMeshes.spruce_far(0.4, 5)
		"fir", "larch": return TreeMeshes.plates_far(id)
		"tall_conifer": return TreeMeshes.spruce_far(4.0)
		"tiny_conifer": return TreeMeshes.spruce_far(0.7, 5, 0.0, 2, 0)
		"tiny_fir": return TreeMeshes.plates_far("fir", 5, 5, 2, 0)
		"tiny_larch": return TreeMeshes.plates_far("larch", 5, 5, 2, 0)
		"tiny_beech": return LeafTrees.tiny()
		"flown_beech": return LeafTrees.flown()
		"tiny_ash": return LeafTrees.tiny(18, 4.3, "ash")
		"tiny_hazel": return LeafTrees.tiny(14, 2.5, "hazel")
		"shade_conifer": return TreeMeshes.spruce_far(0.7, 6, 0.32 if PlantStyle.trees_painted() else 0.0, 0, 0)
		"shade_beech": return LeafTrees.tiny(28, 2.5)
	return LeafTrees.far(id)
