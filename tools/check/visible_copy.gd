class_name VisibleCopy
extends RefCounted
## Makes everything one can see touchable for rays, on a layer of its own. So a ray
## can compare what is seen with what one bumps into.

const LAYER: int = 1 << 19
## Things that show only from closer than this are too small to count.
const SMALLEST_REACH: float = 45.0
## Things that grow, move or belong to the land.
const LEFT_OUT: Array[String] = ["Terrain", "Grass", "Flowers", "SmallLife", "Townsfolk", "FarTowns", "Forest", "Rocks", "LakeBoats", "RowingBoat", "Signs", "CityLights"]

var meshes: int = 0


func _init(world: Node, area: Rect2) -> void:
	for part: Node in world.get_children():
		if not String(part.name) in LEFT_OUT:
			_copy(part, area)


func _copy(node: Node, area: Rect2) -> void:
	# The list grows while we add.
	for child: Node in node.get_children():
		_copy(child, area)
	var seen := node as MeshInstance3D
	if seen == null or seen.mesh == null or not seen.is_visible_in_tree() or seen.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return
	if seen.visibility_range_begin > 0.0 or (seen.visibility_range_end > 0.0 and seen.visibility_range_end < SMALLEST_REACH):
		return
	var box: AABB = seen.global_transform * seen.get_aabb()
	if not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).intersects(area):
		return
	var faces: PackedVector3Array = seen.mesh.get_faces()
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	var holder: int = body.create_shape_owner(body)
	body.shape_owner_add_shape(holder, shape)
	body.set_meta(&"owner_name", owner_of(seen))
	seen.add_child(body)
	meshes += 1


## The script that made a node, for the list of findings.
static func owner_of(node: Node) -> String:
	if node == null:
		return "trees and rocks"   # bodies without a node
	if node.has_meta(&"owner_name"):
		return node.get_meta(&"owner_name")
	var above: Node = node
	while above != null:
		if above.get_script() != null:
			return (above.get_script() as Script).resource_path.get_file().get_basename()
		above = above.get_parent()
	return "?"
