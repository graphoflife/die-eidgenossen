extends CollectionGroup
## Flowers, and the herbs and mushrooms of the forest floor.

const FLOWERS: GDScript = preload("res://scripts/world/flowers.gd")
const TREES: GDScript = preload("res://scripts/lab/collection/groups/trees_group.gd")
## What has no species of its own.
const FALLEN: Dictionary = {Undergrowth.TWIGS: "twigs", Undergrowth.CONES: "cones", Undergrowth.LITTER: "fallen_leaves"}
const MUSHROOMS: Array[int] = [Undergrowth.MOREL, Undergrowth.FLY_AGARIC, Undergrowth.CHANTERELLE, Undergrowth.CEP]

## So many stand together, within this radius: a single one is lost on the plinth.
const TUFT: int = 9
const TUFT_WIDE: float = 0.17
## Wider ones stand alone.
const ALONE_FROM: float = 0.40

var _under := Undergrowth.new(null)
var _meshes: Array[ArrayMesh] = []
var _material: ShaderMaterial


func _init() -> void:
	word = "collection.flowers"


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_under.free()


func fill() -> void:
	line("collection.flowers")
	for i: int in FLOWERS.KINDS.size():
		var kind: Dictionary = FLOWERS.KINDS[i]
		var seeds: String = "_seeds" if kind.has("later") or kind.has("fruit") else ""
		add("plant.%s%s" % [kind.species, seeds], _flower.bind(i), {"rooted": true})
	line("collection.herbs")
	for kind: int in Undergrowth.KIND_COUNT:
		if kind in TREES.BUSHES or kind in TREES.BLOOM_OF.values() or kind in MUSHROOMS or kind == Undergrowth.STRAWBERRIES:
			continue
		add(_word_of(kind), _herb.bind(kind), {"rooted": true})
	add("plant.wild_strawberry_ripe", _herb.bind(Undergrowth.STRAWBERRIES), {"rooted": true})
	line("collection.mushrooms")
	for kind: int in MUSHROOMS:
		add(_word_of(kind), _herb.bind(kind), {"rooted": true})


func _word_of(kind: int) -> String:
	return "plant." + str(FALLEN.get(kind, Undergrowth.SPECIES[kind]))


func _paint() -> ShaderMaterial:
	if _material == null:
		_material = TreeKinds.lasting_material().duplicate()
		_material.set_shader_parameter(&"tree_height", 3.0)
		_material.set_shader_parameter(&"draws_back", 0.0)
	return _material


func _flower(index: int) -> Node3D:
	var kind: Dictionary = FLOWERS.KINDS[index]
	return _tuft(HighFlowers.make(kind.shape) if kind.has("shape") else FlowerMeshes.build(kind, 900 + index), 0)


func _herb(kind: int) -> Node3D:
	if _meshes.is_empty():
		_meshes = _under._make_meshes()
	return _tuft(_meshes[kind], Undergrowth.SHADES[kind])


func _tuft(mesh: ArrayMesh, shade: int) -> Node3D:
	var size: Vector3 = mesh.get_aabb().size
	if maxf(size.x, size.z) > ALONE_FROM:
		return plant(mesh, shade, _paint())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	for i: int in TUFT:
		# As the seeds in a sunflower: even, but not in rows.
		var at: Vector2 = Vector2.from_angle(i * 2.4) * sqrt(float(i) / TUFT) * TUFT_WIDE
		places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), Vector3(at.x, 0, at.y)))
		customs.append(Color(rng.randf_range(0.85, 1.12), rng.randf_range(0.92, 1.08), rng.randf(), shade))
	return Planting.make(mesh, places, customs, Vector3.ZERO, _paint())
