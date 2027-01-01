extends Node
## Open tools/roof_test.tscn and press F6, also with --headless: goes to places with houses, looks
## down on every building as the eye sees it and drops a ray on it. Does the solid roof lie where
## the drawn one lies? Then the player falls on one roof of every kind and must stand there.

@export var places: Array[StringName] = [&"lucerne_1478"]
## Distance between two rays, metres.
@export var step: float = 0.7
## A solid that lies so far from what one sees is wrong, metres.
@export var gap: float = 0.05
## Loose tiles, stones and beams on a roof are not asked: a face must be so large, square metres.
@export var least_face: float = 0.45
## Roofs start so high above the ground, metres.
@export var above: float = 1.9
## So many of a hundred rays may hit the edge of something.
@export var edges: float = 3.0
## Steeper than this one slides, and nobody asks for more: upright part of the normal.
@export var flattest: float = 0.30
## Prints every wrong ray of this kind of building.
@export var show_all: String = ""

## Not part of the land: they move, or nobody can reach them.
const LEFT_OUT: Array[String] = ["Player", "Townsfolk", "Boat", "SmallLife", "Folk", "Rain", "FarTowns", "Crowd", "Market", "Signpost", "Quays"]

## Walls, stairs and small things have their own tests.
const NO_BUILDING: Array[String] = ["quays", "small_bridges", "quay_ground", "quay_things", "square_things", "quay_ships", "paddle_steamer", "seebruecke", "ranft_things", "signpost"]

var _failures: int = 0
var _shape: TerrainShape
var _tops: Dictionary[Vector2i, Vector3] = {}   ## height, area of the face, upright part of its normal
var _kind: Dictionary[Vector2i, String] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Season.use(&"summer")
	Journey.flies = false
	for id: StringName in places:
		await _look_at(id)
	print("roof test: %d failure(s)" % _failures)
	get_tree().quit(mini(_failures, 1))


func _look_at(id: StringName) -> void:
	var region: Dictionary = Regions.find(id)
	var year: int = WorldTime.year
	if not region.is_empty() and not WorldTime.holds(region):
		year = int(region.get("from", region.get("to", year)))
	Journey.travel(id, year)
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	_shape = TerrainShape.shared()
	_tops.clear()
	_kind.clear()
	for found: Node in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
		_draw(found as MeshInstance3D)
	await _drop_rays(id)
	await _drop_player(id)


## Which building: the first script upwards that has a name.
func _name_of(node: Node) -> String:
	while node != null:
		var script := node.get_script() as Script
		if script != null and script.resource_path != "":
			return script.resource_path.get_file().get_basename()
		node = node.get_parent()
	return "?"


func _draw(it: MeshInstance3D) -> void:
	if it.mesh == null or not it.is_visible_in_tree() or it.visibility_range_begin > 0.0 or it.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return
	var way: String = String(it.get_path())
	if LEFT_OUT.any(func(part: String) -> bool: return way.contains(part)):
		return
	var kind: String = _name_of(it)
	if kind in NO_BUILDING:
		return
	for i: int in it.mesh.get_surface_count():
		var paint := (it.material_override if it.material_override != null else it.mesh.surface_get_material(i)) as ShaderMaterial
		if paint == null or not paint.shader.resource_path.get_file() in ["building.gdshader", "modern.gdshader"]:
			continue
		var arrays: Array = it.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = it.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		_bend(points, arrays, it.global_transform)
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k: int in range(0, order.size(), 3):
			_draw_face(points[order[k]], points[order[k + 1]], points[order[k + 2]], kind)


## Old houses stand crooked: the shader moves their corners.
func _bend(points: PackedVector3Array, arrays: Array, stands: Transform3D) -> void:
	if arrays[Mesh.ARRAY_CUSTOM1] == null or (arrays[Mesh.ARRAY_CUSTOM1] as PackedByteArray).is_empty():
		return
	var marks: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM1]
	var plain: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i: int in points.size():
		if marks.decode_half(i * 4 + 2) >= 3.0:
			points[i] += MeshSketch.bent_by(points[i], plain[i].y - marks.decode_half(i * 4))


func _draw_face(a: Vector3, b: Vector3, c: Vector3, kind: String) -> void:
	var out: Vector3 = (c - a).cross(b - a)
	var area: float = out.length() * 0.5
	if area < 0.02 or out.y < area * 0.1:
		return
	var low := Vector2i((Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z))) / step).ceil())
	var high := Vector2i((Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z))) / step).floor())
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var at := Vector2(x, z) * step
			if not Geometry2D.point_is_inside_triangle(at, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
				continue
			var y: float = a.y - (out.x * (at.x - a.x) + out.z * (at.y - a.z)) / out.y
			var key := Vector2i(x, z)
			if not _tops.has(key) or _tops[key].x < y:
				_tops[key] = Vector3(y, area, out.normalized().y)
				_kind[key] = kind


func _drop_rays(id: StringName) -> void:
	var space: PhysicsDirectSpaceState3D = (get_tree().current_scene as Node3D).get_world_3d().direct_space_state
	var asked: Dictionary[String, int] = {}
	var wrong: Dictionary[String, Array] = {}
	await get_tree().physics_frame
	for key: Vector2i in _tops:
		var top: Vector3 = _tops[key]
		var at := Vector2(key) * step
		if top.y < least_face or top.z < flattest or maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF or top.x < maxf(_shape.height_at(at.x, at.y), _shape.water_level_at(at.x, at.y)) + above:
			continue
		var kind: String = _kind[key]
		asked[kind] = asked.get(kind, 0) + 1
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, top.x + 6.0, at.y), Vector3(at.x, top.x - 30.0, at.y))
		var hit: Dictionary = space.intersect_ray(ray)
		var off: float = hit.position.y - top.x if not hit.is_empty() else -30.0
		if absf(off) > gap / top.z:
			if not wrong.has(kind):
				wrong[kind] = []
			if kind == show_all:
				print("%s  %.2f  %s  %s" % [at, off, hit.get("normal"), PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape((hit.collider as CollisionObject3D).get_rid(), hit.shape)) if not hit.is_empty() else -1])
			(wrong[kind] as Array).append([off, at, top.x, _name_of(hit.collider) if not hit.is_empty() else "nothing"])
	for kind: String in asked:
		var bad: Array = wrong.get(kind, [])
		var share: float = 100.0 * bad.size() / asked[kind]
		var sum: String = ""
		if not bad.is_empty():
			var above_it: int = bad.filter(func(one: Array) -> bool: return one[0] > 0.0).size()
			bad.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0]) > absf(b[0]))
			sum = "; %d too high, %d too low, " % [above_it, bad.size() - above_it]
			for one: Array in [bad[0], bad[bad.size() / 2], bad[-1]]:
				sum += "%.2f m at %.1f, %.1f (%.1f up) on " % [one[0], one[1].x, one[1].y, one[2]] + (one[3] as String) + "  "
		_check(share <= edges or bad.size() < 4, "%s, %s: %.1f of 100 rays off by more than %d cm (%d rays)%s" % [id, kind, share, roundi(gap * 100.0), asked[kind], sum])


## The flattest wide spot of each kind: the player falls on it and must stay up there.
func _drop_player(id: StringName) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	var best: Dictionary[String, Vector2i] = {}
	for key: Vector2i in _tops:
		var top: Vector3 = _tops[key]
		if top.y < 2.0 or maxi(absi(key.x), absi(key.y)) * step > TerrainShape.HALF - 90.0 or top.x < _shape.height_at(key.x * step, key.y * step) + 3.0:
			continue
		var kind: String = _kind[key]
		var beside: Array = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
		if not beside.all(func(way: Vector2i) -> bool: return _tops.has(key + way) and absf(_tops[key + way].x - top.x) < step * 1.2):
			continue
		if not best.has(kind) or _tops[best[kind]].z < top.z:
			best[kind] = key
	for kind: String in best:
		var top: Vector3 = _tops[best[kind]]
		player.global_position = Vector3(best[kind].x * step, top.x + 2.0, best[kind].y * step)
		player.velocity = Vector3.ZERO
		var lowest: float = INF
		for i: int in 90:
			await get_tree().physics_frame
			if player.is_on_floor():
				break
		lowest = player.global_position.y
		_check(player.is_on_floor() and absf(lowest - top.x) < (0.5 if lowest < top.x else 1.0), "%s, %s: whoever falls on the roof stands on it (%.2f m from it, slope %d degrees)" % [id, kind, lowest - top.x, roundi(rad_to_deg(acos(top.z)))])


func _check(good: bool, what: String) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
