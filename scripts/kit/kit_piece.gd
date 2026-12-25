class_name KitPiece
extends RefCounted
## What a part of the building kit makes for one stretch or one square: the shape
## from near and from afar, and simple volumes to bump into. Holds no node and
## can be filled on any core; nodes() turns it into nodes that are not in the scene yet.
## Places are given in the world.

## From here on, in metres, the plain shape takes over.
const NEAR_REACH: float = 70.0
const FAR_REACH: float = 1600.0

var origin: Vector3
## Drawn at every distance.
var always := MeshSketch.new()
## Stones and boards, and what replaces them from afar.
var near := MeshSketch.new()
var far := MeshSketch.new()
var rng := RandomNumberGenerator.new()
var _solids: Array[Shape3D] = []
var _solid_places: Array[Transform3D] = []


## The seed comes from the place, never from the order of building.
func _init(at: Vector3) -> void:
	origin = at
	for sketch: MeshSketch in [always, near, far]:
		sketch.wraps = true
	rng.seed = hash(Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0)))


func shade(color: Color, spread: float = 0.12) -> Color:
	return BuildingParts.shade(color, rng, spread)


## A flat face whose corners may run either way round; `out` = where it looks.
func face(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color) -> void:
	# Two corners may be the same at a sharp bend.
	var normal: Vector3 = (c - a).cross(b - a) + (d - a).cross(c - a)
	if normal.length_squared() < 1e-8:
		return
	if normal.dot(out) > 0.0:
		sketch.quad(a - origin, b - origin, c - origin, d - origin, color)
	else:
		sketch.quad(b - origin, a - origin, d - origin, c - origin, color)


func block(sketch: MeshSketch, at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	sketch.box(at - origin, size, color, turn)


## Solid box that also blocks.
func solid_box(at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_solids.append(box)
	_solid_places.append(Transform3D(turn, at))


## Solid between any corners, for pieces that share theirs with the neighbours.
func solid_hull(corners: PackedVector3Array) -> void:
	var near_by := PackedVector3Array()
	for corner: Vector3 in corners:
		near_by.append(corner - origin)
	var hull := ConvexPolygonShape3D.new()
	hull.points = near_by
	_solids.append(hull)
	_solid_places.append(Transform3D(Basis.IDENTITY, origin))


func is_empty() -> bool:
	return always.is_empty() and near.is_empty() and far.is_empty()


func nodes() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for sketch: MeshSketch in [always, near, far]:
		if sketch.is_empty():
			continue
		var instance := MeshInstance3D.new()
		instance.mesh = sketch.commit()
		instance.material_override = BuildingParts.material()
		instance.position = origin
		instance.visibility_range_end = NEAR_REACH if sketch == near else FAR_REACH
		if sketch == far:
			instance.visibility_range_begin = NEAR_REACH
		found.append(instance)
	if not _solids.is_empty():
		var body := StaticBody3D.new()
		for i: int in _solids.size():
			var holder: int = body.create_shape_owner(body)
			body.shape_owner_set_transform(holder, _solid_places[i])
			body.shape_owner_add_shape(holder, _solids[i])
		found.append(body)
	return found
