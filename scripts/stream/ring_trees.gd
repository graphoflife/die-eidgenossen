class_name RingTrees
extends RefCounted
## The tiny trees of NearWoods: from where the simple ones end to where one stands for a few, each on its own
## spot, as in a place. Those of a place stay to the horizon; these shrink again at the outer end.

## The same meshes as in TreeKinds, only that they also end. Made once, on whatever core needs them first.
var _meshes: Dictionary[String, ArrayMesh] = {}
var _lock := Mutex.new()
var _material: ShaderMaterial


func _init() -> void:
	_material = TreeKinds.material().duplicate()


## They grow while the simple ones go, and go while the ones for a few grow, metres from the eye.
func tell(inner: Vector2, outer: Vector2) -> void:
	_material.set_shader_parameter(&"near_until", inner)
	_material.set_shader_parameter(&"far_until", outer)


## The trees of one cell, by kind. Any core.
func draw(into: Node3D, places: Dictionary[String, Array], customs: Dictionary[String, Array], reach: float) -> void:
	var tiny: Dictionary[String, Array] = {}
	var colours: Dictionary[String, Array] = {}
	for kind: String in places:
		var group: String = TreeKinds.tiny_group(kind)
		if not tiny.has(group):
			tiny[group] = [] as Array[Transform3D]
			colours[group] = [] as Array[Color]
		for place: Transform3D in places[kind]:
			(tiny[group] as Array[Transform3D]).append(place.scaled_local(TreeKinds.tiny_scale(kind)))
		(colours[group] as Array[Color]).append_array(customs[kind])
	for group: String in tiny:
		var here: Array[Transform3D] = tiny[group]
		var middle: Vector3 = here[0].origin
		var box: AABB = TreeKinds.box_of(here, middle)
		var spread: float = TreeKinds.spread_of(here, middle, box)
		var part: MultiMeshInstance3D = Planting.make(_mesh(group), here, colours[group], middle, _material)
		# Before the ring is open the simple ones end sooner, so these begin sooner too: half as far.
		part.visibility_range_begin = maxf(TreeKinds.far_until().x * 0.5 - spread, 0.0)
		part.visibility_range_end = reach + spread
		part.custom_aabb = box
		into.add_child(part)


func _mesh(group: String) -> ArrayMesh:
	_lock.lock()
	if not _meshes.has(group):
		_meshes[group] = _make(group)
	var found: ArrayMesh = _meshes[group]
	_lock.unlock()
	return found


## As in TreeKinds._make(), but born at the first limit and gone at the second one.
static func _make(group: String) -> ArrayMesh:
	match group:
		"tiny_fir": return TreeMeshes.plates_far("fir", 5, 5, 1, 2)
		"tiny_larch": return TreeMeshes.plates_far("larch", 5, 5, 1, 2)
		"tiny_beech": return LeafTrees.tiny(20, 4.3, "beech", 1, 2)
		"tiny_ash": return LeafTrees.tiny(18, 4.3, "ash", 1, 2)
		"tiny_hazel": return LeafTrees.tiny(14, 2.5, "hazel", 1, 2)
	return TreeMeshes.spruce_far(0.7, 5, 0.0, 1, 2)
