extends Node
## Open tools/overlap_check.tscn (or overlap_check_pilatus.tscn) and press F6.
## Finds things that stand inside each other: a tree in a house, a rock on the
## path, a fence through a wall, a stone in the air. Prints how many of each
## pair there are and where. Needs a window: without one Godot forgets where
## the many copies stand.

@export var scene: String = "res://scenes/entlebuch_1478.tscn"
## Things smaller than this may touch anything, metres.
@export var smallest: float = 0.45
## Solid things may reach into each other this far, metres.
@export var allowed_depth: float = 0.35
## So far from the ground counts as floating, metres.
@export var allowed_gap: float = 0.30
@export var examples: int = 4

## Moving things and what covers everything.
const SKIP: Array[String] = ["Grass", "SmallLife", "Townsfolk", "CityLights", "Water", "FarLakes", "FarTowns"]
## Steps, walls and stones along a path belong there.
const PATH_BUILDERS: Array[String] = ["way_works.gd", "trail_marks.gd", "pilatus_marks.gd"]

var _shape: TerrainShape
var _space: PhysicsDirectSpaceState3D
var _found: Dictionary = {}
var _spots: Dictionary = {}
var _ground: Array[RID] = []
var _things: Array[Dictionary] = []


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_window().size = Vector2i(160, 90)
	get_viewport().disable_3d = true
	var place: Node = (load(scene) as PackedScene).instantiate()
	add_child(place)
	_shape = TerrainShape.shared()
	await get_tree().create_timer(1.5).timeout
	await get_tree().physics_frame
	_space = (place as Node3D).get_world_3d().direct_space_state
	var boxes: Array[CollisionShape3D] = []
	for system: Node in place.get_node("World").get_children():
		if not String(system.name) in SKIP:
			_collect(system, boxes)
	for box: CollisionShape3D in boxes:
		_test_solid(box)
	for thing: Dictionary in _things:
		_test_thing(thing)
	_test_pairs()
	var names: Array = _found.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _found[a].size() > _found[b].size())
	var total: int = 0
	for what: String in names:
		total += _found[what].size()
		print("PAIR %5d  %s  %s" % [_found[what].size(), what, ", ".join(_found[what].slice(0, examples))])
	print("overlap check of %s: %d in %d things and %d solids" % [scene.get_file(), total, _things.size(), boxes.size()])
	get_tree().quit()


func _collect(top: Node, boxes: Array[CollisionShape3D]) -> void:
	var open: Array[Node] = [top]
	while not open.is_empty():
		var node: Node = open.pop_back()
		open.append_array(node.get_children(true))
		var shape: CollisionShape3D = node as CollisionShape3D
		if shape != null:
			if shape.shape is HeightMapShape3D or shape.shape is WorldBoundaryShape3D:
				_ground.append((shape.get_parent() as CollisionObject3D).get_rid())
			elif not shape.disabled:
				boxes.append(shape)
		var many: MultiMeshInstance3D = node as MultiMeshInstance3D
		if many != null and many.multimesh != null and many.multimesh.mesh != null and many.multimesh.transform_format == MultiMesh.TRANSFORM_3D:
			var size: AABB = many.multimesh.mesh.get_aabb()
			var maker: String = _maker(many)
			for i: int in many.multimesh.instance_count:
				var at: Transform3D = many.global_transform * many.multimesh.get_instance_transform(i)
				var room: AABB = at * size
				if absf(at.origin.x) > TerrainShape.HALF or absf(at.origin.z) > TerrainShape.HALF:
					continue
				if maxf(room.size.x, maxf(room.size.y, room.size.z)) < smallest:
					continue
				_things.append({maker = maker, at = at.origin, room = room, top = room.end.y})


## The script that made it.
func _maker(node: Node) -> String:
	while node != null:
		var script: Script = node.get_script()
		if script != null:
			return script.resource_path.get_file()
		node = node.get_parent()
	return "?"


## Detail levels of one thing stand at the same spot and count once.
func _note(what: String, at: Vector3) -> void:
	var spot: Vector3i = Vector3i((at * 5.0).round())
	if not _spots.has(what):
		_spots[what] = {}
		_found[what] = []
	if _spots[what].has(spot):
		return
	_spots[what][spot] = true
	_found[what].append("(%.0f, %.0f)" % [at.x, at.z])


## Walls of one house touch; two houses, or a house and a fence, must not.
func _test_solid(own: CollisionShape3D) -> void:
	var room := own.shape as BoxShape3D
	if room == null:
		return
	var small: Vector3 = room.size * own.global_basis.get_scale() - Vector3.ONE * allowed_depth * 2.0
	if minf(small.x, minf(small.y, small.z)) <= 0.0 and maxf(room.size.x, room.size.z) < 1.2:
		return
	var probe := BoxShape3D.new()
	probe.size = small.max(Vector3.ONE * 0.05)
	var question := PhysicsShapeQueryParameters3D.new()
	question.shape = probe
	question.transform = own.global_transform.orthonormalized()
	question.exclude = _ground
	var maker: String = _maker(own)
	var is_large: bool = minf(room.size.x, minf(room.size.y, room.size.z)) > 2.5
	for hit: Dictionary in _space.intersect_shape(question, 24):
		# Tree trunks are bodies without a node; trees are compared as pictures, not here.
		if hit.collider == null:
			continue
		var body: CollisionObject3D = hit.collider
		var other := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if other == null or other == own or other.get_instance_id() < own.get_instance_id():
			continue
		var name_b: String = _maker(other)
		if name_b == maker:
			var second := other.shape as BoxShape3D
			if not is_large or second == null or minf(second.size.x, minf(second.size.y, second.size.z)) < 2.5:
				continue
		var pair: Array = [maker, name_b]
		pair.sort()
		_note("solid %s + %s" % pair, own.global_position)


func _test_thing(thing: Dictionary) -> void:
	var at: Vector3 = thing.at
	var room: AABB = thing.room
	var maker: String = thing.maker
	var ground: float = _shape.height_at(at.x, at.z)
	var question := PhysicsPointQueryParameters3D.new()
	question.exclude = _ground
	question.position = Vector3(at.x, at.y + minf(0.5, room.size.y * 0.5), at.z)
	for hit: Dictionary in _space.intersect_point(question, 4):
		var other: String = _maker(hit.collider)
		# Trunks near the player are solid but belong to no script.
		if other != maker and other != "?":
			_note("%s in %s" % [maker, other], at)
			break
	var from_ground: float = room.position.y - ground
	if from_ground > allowed_gap and from_ground < 3.0:
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, Vector3(at.x, ground - 0.1, at.z))
		ray.exclude = _ground
		if _space.intersect_ray(ray).is_empty():
			_note("%s in the air" % maker, at)
	if absf(from_ground) > 3.0 or maker in PATH_BUILDERS:
		return
	var width: float = maxf(room.size.x, room.size.z)
	if (room.size.y > 0.35 and width > 0.4) and _shape.trodden_distance(at.x, at.z) < -0.1:
		_note("%s on a path" % maker, at)
	if room.size.y > 2.5 and _shape.water_depth_at(at.x, at.z) > 0.7:
		_note("%s in the water" % maker, at)


## Trunks inside rocks, and so on: things without a body of their own.
func _test_pairs() -> void:
	const CELL: float = 4.0
	var cells: Dictionary = {}
	for i: int in _things.size():
		var at: Vector3 = _things[i].at
		var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	for i: int in _things.size():
		var tree: Dictionary = _things[i]
		if tree.room.size.y < 2.5:
			continue
		var home := Vector2i(floori(tree.at.x / CELL), floori(tree.at.z / CELL))
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				for k: int in cells.get(home + Vector2i(dx, dz), PackedInt32Array()):
					var other: Dictionary = _things[k]
					if k == i or tree.at.distance_squared_to(other.at) < 0.04:
						continue
					if (other.maker == tree.maker and other.room.size.y > 2.5 and k < i):
						continue
					var gap: float = Vector2(tree.at.x, tree.at.z).distance_to(Vector2(other.at.x, other.at.z))
					var width: float = 0.35 if other.room.size.y > 2.5 else minf(other.room.size.x, other.room.size.z) * 0.32
					# Leaves and low bushes may touch a trunk; solid lumps may not.
					if gap < width and (other.room.size.y > 2.5 or other.maker.contains("rock") or other.maker.contains("wood")):
						_note("trunk of %s in %s" % [tree.maker, other.maker], tree.at)
