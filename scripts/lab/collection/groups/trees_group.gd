extends CollectionGroup
## Trees, the bushes of the undergrowth, and what lies in the wood.

const BUSHES: Array[int] = [Undergrowth.HAZEL, Undergrowth.MOUNTAIN_PINE, Undergrowth.JUNIPER, Undergrowth.GREEN_ALDER, Undergrowth.ALPINE_ROSE, Undergrowth.HAIRY_ROSE, Undergrowth.BILBERRY, Undergrowth.BRAMBLE]
const DEAD: Array[String] = ["old_trunk", "fresh_trunk", "uprooted", "snag", "stump", "branch", "driftwood", "brushwood"]
## Blooms and fruits are meshes of their own that belong to a plant.
const BLOOM_OF: Dictionary = {Undergrowth.ALPINE_ROSE: Undergrowth.ROSE_BLOOM, Undergrowth.HAIRY_ROSE: Undergrowth.HAIRY_BLOOM}

var _bushes := Undergrowth.new(null)
var _wood := DeadWood.new()
var _meshes: Array[ArrayMesh] = []
var _wood_meshes: Array[ArrayMesh] = []


func _init() -> void:
	word = "collection.trees"


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_bushes.free()
		_wood.free()


func fill() -> void:
	line("collection.trees")
	for kind: String in TreeKinds.KINDS:
		if kind != "hazel":
			add("tree." + kind, _tree.bind(kind), {"rooted": true, "foot": Vector2(2.2, 2.2)})
	line("collection.bushes")
	for kind: int in BUSHES:
		add("plant." + Undergrowth.SPECIES[kind], _bush.bind(kind), {"rooted": true})
	line("collection.dead_wood")
	for kind: int in DeadWoodPlan.KIND_COUNT:
		add("wood." + (DEAD[kind] if kind < DEAD.size() else str(kind)), _dead.bind(kind), {"rooted": true, "turn": PI * 0.5})


func _tree(kind: String) -> Node3D:
	return plant(TreeKinds.near(kind), TreeKinds.KINDS[kind][1], TreeKinds.lasting_material())


func _bush(kind: int) -> Node3D:
	if _meshes.is_empty():
		_meshes = _bushes._make_meshes()
	var made: Node3D = plant(_meshes[kind], Undergrowth.SHADES[kind], TreeKinds.lasting_material())
	if BLOOM_OF.has(kind):
		made.add_child(plant(_meshes[BLOOM_OF[kind]], Undergrowth.SHADES[BLOOM_OF[kind]], TreeKinds.lasting_material()))
	return made


func _dead(kind: int) -> Node3D:
	if _wood_meshes.is_empty():
		_wood_meshes = _wood._make_meshes()
	return plant(_wood_meshes[kind], DeadWood.SURFACES[kind], TreeKinds.lasting_material())
