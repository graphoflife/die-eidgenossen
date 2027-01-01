class_name PlantedTrees
extends Node3D
## Trees that people have planted in Lucerne: orchards, limes in the
## churchyard, hedges. The same meshes, material and seasons as the forest
## (tree_kinds.gd), one MultiMesh for each kind in each part of the town.

const CELL: float = 64.0
## Mesh of leaf_trees.gd, brightness, warmth, size, width.
const KINDS: Dictionary = {
	&"apple": ["apple", 0.95, 1.05, 1.0, 1.0], &"cherry": ["cherry", 1.0, 1.0, 1.0, 1.0], &"pear": ["pear", 1.0, 1.0, 1.0, 1.0],
	&"lime": ["maple", 1.05, 0.95, 0.92, 0.95], &"bush": ["hazel", 1.0, 1.0, 0.8, 1.0], &"hedge": ["hazel", 0.8, 0.9, 0.62, 0.85], &"willow": ["willow", 1.0, 1.0, 0.85, 0.95],
}

var _places: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _trunk := CylinderShape3D.new()


func _init() -> void:
	_rng.seed = 512
	_trunk.radius = 0.28
	_trunk.height = 4.0


func add(kind: StringName, at: Vector3, size: float = 1.0) -> void:
	var key := Vector2i((Vector2(at.x, at.z) / CELL).floor())
	if not _places.has(key):
		_places[key] = {}
	var values: Array = KINDS[kind]
	# Kinds with the same mesh are drawn together.
	var mesh: String = values[0]
	if not _places[key].has(mesh):
		_places[key][mesh] = [] as Array[Array]
	var high: float = size * float(values[3]) * _rng.randf_range(0.82, 1.14)
	var wide: float = high * float(values[4]) * _rng.randf_range(0.92, 1.1)
	var tilt := Basis.from_euler(Vector3(_rng.randf_range(-0.09, 0.09), _rng.randf() * TAU, _rng.randf_range(-0.09, 0.09)))
	(_places[key][mesh] as Array[Array]).append([Transform3D(tilt * Basis.from_scale(Vector3(wide, high, wide)), at - Vector3.UP * 0.05), values])


## Call after all trees are added.
func grow() -> void:
	var material: ShaderMaterial = TreeKinds.material()
	var body := StaticBody3D.new()
	add_child(body)
	for key: Vector2i in _places:
		var origin: Vector3 = TerrainShape.shared().on_ground((Vector2(key) + Vector2.ONE * 0.5) * CELL)
		var bounds := AABB(Vector3(-CELL * 0.5, -2.0, -CELL * 0.5), Vector3(CELL, 4.0, CELL))
		# Instance, shape, and do near and simple look the same.
		var shapes: Array[Array] = []
		var all: Array[Transform3D] = []
		for mesh: String in _places[key]:
			var bush: bool = mesh == "hazel"
			var number: float = LeafTrees.KINDS[mesh].number
			var shadow_size: Vector3 = LeafTrees.far_scale(mesh, "beech")
			var places: Array[Transform3D] = []
			var tiny_places: Array[Transform3D] = []
			var shadow_places: Array[Transform3D] = []
			var customs: Array[Color] = []
			for tree: Array in _places[key][mesh]:
				var place: Transform3D = tree[0]
				var values: Array = tree[1]
				places.append(place)
				tiny_places.append(place.scaled_local(TreeKinds.tiny_scale(mesh)))
				shadow_places.append(place.scaled_local(shadow_size))
				customs.append(Color(_rng.randf_range(0.82, 1.18) * float(values[1]), _rng.randf_range(0.85, 1.12) * float(values[2]), _rng.randf(), number))
				bounds = bounds.expand(place.origin - origin - Vector3.UP).expand(place.origin - origin + Vector3.UP * 13.0)
				if not bush:
					_add_trunk(body, place.origin)
			all.append_array(places)
			var same: bool = TreeKinds.is_same_tree(mesh)
			shapes.append([Planting.make(TreeKinds.near(mesh), places, customs, origin, material), TreeKinds.Shape.NEAR, same])
			shapes.append([Planting.make(TreeKinds.far(TreeKinds.KINDS[mesh][0]), places, customs, origin, material), TreeKinds.Shape.SIMPLE, same])
			shapes.append([Planting.make(TreeKinds.far(TreeKinds.tiny_group(mesh)), tiny_places, customs, origin, material), TreeKinds.Shape.TINY, same])
			# As in forest.gd: one simple shape casts the shadow, near and far.
			var shadow: MultiMeshInstance3D = Planting.make(TreeKinds.far("shade_beech"), shadow_places, customs, origin, material)
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_show(shadow, bounds)
		var spread: float = TreeKinds.spread_of(all, origin, bounds)
		for one: Array in shapes:
			_show(one[0], bounds)
			TreeKinds.show_by_distance(one[0], one[1], one[2], spread)
	_places.clear()
	Ahead.listen(Quality.changed, _apply_quality)


func _show(instance: MultiMeshInstance3D, bounds: AABB) -> void:
	instance.custom_aabb = bounds.grow(3.0)
	add_child(instance)


func _apply_quality() -> void:
	if is_inside_tree():
		TreeKinds.apply_quality(get_tree())


func _add_trunk(body: StaticBody3D, at: Vector3) -> void:
	var stem := CollisionShape3D.new()
	stem.shape = _trunk
	stem.position = at + Vector3.UP * 1.8
	body.add_child(stem)
