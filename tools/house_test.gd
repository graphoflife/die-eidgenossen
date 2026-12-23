extends Node
## Open tools/house_test.tscn and press F6. Looks at all houses of both places
## from many spots at street level and reports two faults: places where one
## looks into a house from behind its walls, and faces that lie in one plane
## and therefore flicker. Also works with --headless.

@export var eyes_per_house: int = 14
@export var rays_per_eye: int = 60
## Faces of one direction closer than this flicker.
@export var flicker_gap: float = 0.012
## Every how many houses of the town is searched for flicker, which is slow.
@export var flicker_step: int = 6
## How many faults are listed.
@export var examples: int = 16
## Share of the rays that may meet a fault, for the ends of thin things.
@export var allowed: float = 0.0008
@export var allowed_flicker: float = 0.0018

## One place alone; empty = Entlebuch and the old Lucerne.
@export var only: StringName = &""

const EYE: float = 1.6
const CELL: float = 0.6

## Triangles of one mesh, in world coordinates.
class Part:
	var faces: PackedVector3Array
	var box: AABB
	var tree: TriangleMesh
	var tag: String
	var tones: PackedColorArray

var _rng := RandomNumberGenerator.new()
var _parts: Array[Part] = []
var _cells: Dictionary = {}
var _rays: int = 0
var _open: int = 0
var _checked: int = 0
var _flat: int = 0
var _listed: Dictionary = {}
var _failures: int = 0
var _twin: String = ""


func _ready() -> void:
	_rng.seed = 7
	for place: StringName in [&"entlebuch", &"entlebuch_1478", &"entlebuch_pass_1478"]:
		if only == &"" or only == place:
			_test_place(place, ["res://scripts/hamlet/hamlet.gd", "res://scripts/mountain/trail_marks.gd"])
	for town: StringName in [&"lucerne", &"lucerne_1478"]:
		if only == town or (only == &"" and town == &"lucerne"):
			_test_place(town, ["res://scripts/lucerne/town_houses.gd"])
	print("house test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_place(id: StringName, scripts: Array[String]) -> void:
	TerrainShape.use(id)
	var root := Node3D.new()
	add_child(root)
	for path: String in scripts:
		var node: Node3D = (load(path) as GDScript).new()
		root.add_child(node)
	_parts.clear()
	_cells.clear()
	_rays = 0
	_open = 0
	_checked = 0
	_flat = 0
	_listed.clear()
	_collect(root)
	var total: int = 0
	for part: Part in _parts:
		total += int(part.faces.size() / 3.0)
	var kinds: Dictionary = {}
	for part: Part in _parts:
		var reach: String = part.tag.get_slice("reach", 1)
		kinds[reach] = kinds.get(reach, 0) + part.faces.size() / 3000
	print("thousand triangles by reach: ", kinds)
	var sites: Array[Dictionary] = _town_sites() if TerrainShape.shared().is_town() else _hamlet_sites(root)
	for i: int in sites.size():
		_look_at(sites[i], sites, not TerrainShape.shared().is_town() or i % flicker_step == 0)
	print("%s: %d houses, %.2f M triangles, %d rays" % [id, sites.size(), total / 1000000.0, _rays])
	if sites.is_empty():
		_failures += 1
		print("FAIL  no houses found in ", id)
	_check("no view into a house", _open, _rays, allowed)
	_check("no faces in one plane", _flat, _checked, allowed_flicker)
	root.free()


func _check(what: String, faults: int, of: int, share: float) -> void:
	var good: bool = faults <= of * share
	print("%s  %s (%d of %d)" % ["ok  " if good else "FAIL", what, faults, of])
	if not good:
		_failures += 1
	for line: String in _listed.get(what, []):
		print("      ", line)


func _town_sites() -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	for house: Dictionary in TerrainShape.shared().houses():
		sites.append({at = house.at, size = house.size, facing = house.facing, high = house.floors * 2.7 + 5.0, core = _core(house.at, house.size, house.facing, house.wall_top + 0.5 - TerrainShape.shared().height_at(house.at.x, house.at.y), 3.8 if house.arcade else 1.5)})
	return sites


func _hamlet_sites(root: Node) -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	for id: StringName in HamletPlan.current().sites:
		var site: Dictionary = HamletPlan.current().sites[id]
		sites.append({at = site.at, size = site.size, facing = deg_to_rad(site.facing), high = 6.5})
		var house := root.find_child(String(id).to_pascal_case(), true, false) as LogHouse
		# One may look through the open windows of a house with a room.
		if house == null or not house.hollow:
			var top: float = house.base_height + house.wall_height if house != null else Chapel.BASE + Chapel.WALL_HEIGHT
			sites[-1].core = _core(site.at, site.size, deg_to_rad(site.facing), top + 0.3, 1.0)
	var hut: Node3D = root.find_child("Shelter", true, false)
	if hut == null:
		return sites
	sites.append({at = Vector2(hut.global_position.x, hut.global_position.z), size = Vector2(5.4, 5.0), facing = hut.global_rotation.y, high = 4.5})
	return sites


## The inside of a house, which no ray may reach. [place, box in it]
func _core(at: Vector2, size: Vector2, facing: float, top: float, inset: float) -> Array:
	var foot: Vector3 = TerrainShape.shared().on_ground(at)
	return [Transform3D(Basis(Vector3.UP, facing), foot).affine_inverse(), AABB(Vector3(-size.x * 0.5 + inset, 0.8, -size.y * 0.5 + inset), Vector3(size.x - inset * 2.0, top - 0.8, size.y - inset * 2.0))]


## Every mesh of building material below this node. Cloth has two sides in one
## plane on purpose, and glass lies behind its frame.
func _collect(node: Node) -> void:
	var instance := node as MeshInstance3D
	# Plain meshes for the distance are never seen together with the rich ones.
	if instance != null and instance.material_override == BuildingParts.material() and instance.visibility_range_begin == 0.0 and instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		var arrays: Array = instance.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		points = instance.global_transform * points
		var part := Part.new()
		for i: int in range(0, order.size(), 3):
			var alpha: float = colors[order[i]].a
			if alpha > 0.31 and alpha < 0.39:
				continue
			part.tones.append(colors[order[i]])
			for k: int in 3:
				part.faces.append(points[order[i + k]])
		if not part.faces.is_empty():
			part.box = AABB(part.faces[0], Vector3.ZERO)
			for p: Vector3 in part.faces:
				part.box = part.box.expand(p)
			part.tree = TriangleMesh.new()
			part.tree.create_from_faces(part.faces)
			part.tag = "%s/%s reach %d" % [node.get_parent().name, node.name, int(instance.visibility_range_end)]
			_parts.append(part)
	for child: Node in node.get_children():
		_collect(child)


func _look_at(site: Dictionary, sites: Array[Dictionary], for_flicker: bool) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var turn := Basis(Vector3.UP, site.facing)
	var middle: Vector3 = shape.on_ground(site.at)
	var half := Vector3(site.size.x * 0.5, 0, site.size.y * 0.5)
	var near: Array[Part] = []
	for part: Part in _parts:
		if part.box.grow(12.0).has_point(middle):
			near.append(part)
	if for_flicker:
		_cells.clear()
		var room := AABB(middle, Vector3.ZERO).grow(half.length() + 1.5)
		room = room.expand(middle + Vector3.UP * (site.high + 4.0))
		for part: Part in near:
			_sort_faces(part, room)
	for i: int in eyes_per_house:
		var angle: float = _rng.randf() * TAU
		var side := Vector3(sin(angle), 0, cos(angle))
		var out: float = minf((half.x + 0.4) / maxf(absf(side.x), 0.001), (half.z + 0.4) / maxf(absf(side.z), 0.001)) + _rng.randf_range(0.3, 9.0)
		var spot: Vector3 = middle + turn * side * out
		if sites.any(func(other: Dictionary) -> bool: return _inside(other, Vector2(spot.x, spot.z))):
			continue
		var eye: Vector3 = shape.on_ground(Vector2(spot.x, spot.z), EYE)
		for k: int in rays_per_eye:
			var aim: Vector3 = middle + turn * Vector3(_rng.randf_range(-1.1, 1.1) * half.x, _rng.randf_range(0.0, site.high), _rng.randf_range(-1.1, 1.1) * half.z)
			_cast(eye, (aim - eye).normalized(), near, for_flicker, site.get("core", []))


func _inside(site: Dictionary, at: Vector2) -> bool:
	var p: Vector2 = (at - (site.at as Vector2)).rotated(site.facing).abs() - (site.size as Vector2) * 0.5
	return maxf(p.x, p.y) < 0.35


func _cast(from: Vector3, way: Vector3, near: Array[Part], for_flicker: bool, core: Array) -> void:
	_rays += 1
	var best: float = 60.0
	var part: Part = null
	var face: int = 0
	for other: Part in near:
		if other.box.intersects_ray(from, way) == null:
			continue
		var hit: Dictionary = other.tree.intersect_ray(from, way)
		if hit.is_empty():
			continue
		var away: float = from.distance_to(hit.position)
		if away < best:
			best = away
			part = other
			face = hit.face_index
	# This eye has landed in a barrel or a basket.
	if best < 0.4:
		return
	# What lies below the ground or behind a hill cannot be seen.
	var ground: TerrainShape = TerrainShape.shared()
	for i: int in range(1, int(best / 0.5) + 1):
		var p: Vector3 = from + way * minf(i * 0.5, best - 0.05)
		if best < 60.0 and p.y < ground.height_at(p.x, p.z) - 0.02:
			return
	if not core.is_empty():
		var place: Transform3D = core[0]
		var entry: Variant = (core[1] as AABB).intersects_ray(place * from, place.basis * way)
		if entry != null and (place * from).distance_to(entry) < best - 0.3:
			_open += 1
			var world: Vector3 = place.affine_inverse() * (entry as Vector3)
			_list("no view into a house", "inside at %.2f, %.2f, %.2f seen from %.1f, %.1f, %.1f" % [world.x, world.y, world.z, from.x, from.y, from.z])
			return
	if part == null:
		return
	var p: Vector3 = from + way * best
	var a: Vector3 = part.faces[face * 3]
	var n: Vector3 = (part.faces[face * 3 + 2] - a).cross(part.faces[face * 3 + 1] - a).normalized()
	if n.dot(way) > 0.001:
		# The ends of sticks lie on the face in front of them.
		_open += 1
		_list("no view into a house", "%.2f, %.2f, %.2f seen from %.1f, %.1f, %.1f (%s)" % [p.x, p.y, p.z, from.x, from.y, from.z, part.tag + _look(part, face)])
	elif for_flicker and n.dot(way) < -0.05:
		_checked += 1
		if _has_twin(p, n, part.faces[face * 3], part.faces[face * 3 + 1], part.faces[face * 3 + 2]):
			_flat += 1
			_list("no faces in one plane", "%.2f, %.2f, %.2f facing %.1f, %.1f, %.1f (%s)" % [p.x, p.y, p.z, n.x, n.y, n.z, part.tag + _look(part, face) + _twin])


## Colour and longest edge of a face, to find the piece in the code.
func _look(part: Part, face: int) -> String:
	var tone: Color = part.tones[face]
	var a: Vector3 = part.faces[face * 3]
	var b: Vector3 = part.faces[face * 3 + 1]
	var c: Vector3 = part.faces[face * 3 + 2]
	return " colour %.2f %.2f %.2f %.1f, edges %.2f %.2f %.2f" % [tone.r, tone.g, tone.b, tone.a, a.distance_to(b), b.distance_to(c), c.distance_to(a)]


func _list(what: String, line: String) -> void:
	if not _listed.has(what):
		_listed[what] = []
	if (_listed[what] as Array).size() < examples:
		(_listed[what] as Array).append(line)


func _sort_faces(part: Part, room: AABB) -> void:
	for i: int in range(0, part.faces.size(), 3):
		var a: Vector3 = part.faces[i]
		var b: Vector3 = part.faces[i + 1]
		var c: Vector3 = part.faces[i + 2]
		var low: Vector3 = a.min(b).min(c)
		var high: Vector3 = a.max(b).max(c)
		if not room.has_point(a):
			continue
		var from := Vector3i((low / CELL).floor())
		var to := Vector3i((high / CELL).floor())
		var points := PackedVector3Array([a, b, c, (c - a).cross(b - a).normalized()])
		for x: int in range(from.x, to.x + 1):
			for y: int in range(from.y, to.y + 1):
				for z: int in range(from.z, to.z + 1):
					var key := Vector3i(x, y, z)
					if not _cells.has(key):
						_cells[key] = [] as Array[PackedVector3Array]
					(_cells[key] as Array).append(points)


## Another face with the same direction in (almost) the same plane at this point.
func _has_twin(p: Vector3, n: Vector3, a: Vector3, b: Vector3, c: Vector3) -> bool:
	for other: PackedVector3Array in _cells.get(Vector3i((p / CELL).floor()), []):
		if other[3].dot(n) < 0.995 or absf((other[0] - p).dot(other[3])) > flicker_gap:
			continue
		if other[0] == a and other[1] == b and other[2] == c:
			continue
		var q: Vector3 = p - other[3] * (p - other[0]).dot(other[3])
		var inside: bool = true
		for i: int in 3:
			var edge: Vector3 = other[(i + 1) % 3] - other[i]
			# A centimetre from the edge does not count: neighbours meet there.
			if edge.cross(q - other[i]).dot(other[3]) / maxf(edge.length(), 0.0001) > -0.01:
				inside = false
				break
		if inside:
			_twin = "; other gap %.3f edges %.2f %.2f %.2f" % [(other[0] - p).dot(other[3]), other[0].distance_to(other[1]), other[1].distance_to(other[2]), other[2].distance_to(other[0])]
			return true
	return false
