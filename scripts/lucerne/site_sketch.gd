class_name SiteSketch
extends RefCounted
## One piece of ground with everything built on it: large shapes, things that
## only show nearby, leaves, solid boxes. Takes places in the world and keeps
## them relative to its origin. Holds no nodes, so it can be drawn on any thread.

var origin: Vector3
var base := MeshSketch.new()
var near := MeshSketch.new()
var green := MeshSketch.new()
var rng := RandomNumberGenerator.new()
var shape: TerrainShape
## Solid boxes: transform and size in turn.
var box_places: Array[Transform3D] = []
var box_sizes := PackedVector3Array()
## Tops of the piles, in the world: gulls sit there. A row of piles is one solid box.
var pile_tops := PackedVector3Array()
## Filled by finish().
var meshes: Array[ArrayMesh] = []
var near_mesh: ArrayMesh
var leaf_mesh: ArrayMesh
## Roofs and gables as they are drawn, for the bodies.
var roof_faces := PackedVector3Array()


func _init(at: Vector3, land: TerrainShape) -> void:
	origin = at
	shape = land


func ground(at: Vector2, up: float = 0.0) -> Vector3:
	return shape.on_ground(at, up)


func shade(color: Color, spread: float = 0.15) -> Color:
	return BuildingParts.shade(color, rng, spread)


func local(place: Transform3D) -> Transform3D:
	return Transform3D(place.basis, place.origin - origin)


func block(at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY, faces: int = MeshSketch.ALL_FACES) -> void:
	base.box(at - origin, size, color, turn, faces)


func thing(at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	near.box(at - origin, size, color, turn)


func post(from: Vector3, to: Vector3, thick: float, color: Color, sides: int = 5) -> void:
	near.stick(from - origin, to - origin, thick, thick * 0.88, sides, color)


func pile(from: Vector3, to: Vector3, thick: float, color: Color, sides: int = 7) -> void:
	base.stick(from - origin, to - origin, thick, thick * 0.92, sides, color)
	base.disc(to - origin, Vector3.UP, thick * 0.92, sides, BuildingParts.CUT_WOOD * 0.8)
	pile_tops.append(to)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color) -> void:
	if (c - a).cross(b - a).dot(out) > 0.0:
		base.quad(a - origin, b - origin, c - origin, d - origin, color)
	else:
		base.quad(b - origin, a - origin, d - origin, c - origin, color)


func roof(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	TownParts.roof(base, a - origin, b - origin, c - origin, d - origin, color)


func gable(a: Vector3, b: Vector3, top: Vector3, out: Vector3, color: Color) -> void:
	TownParts.gable(base, a - origin, b - origin, top - origin, out, color)


func pane(at: Vector3, size: Vector2, turn: Basis, chance: float = 0.5) -> void:
	TownParts.pane(base, at - origin, size, turn, chance)


func solid(at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	box_places.append(Transform3D(turn, at))
	box_sizes.append(size)


## Bunch of leaves that stands out along `out`.
func leaves(at: Vector3, out: Vector3, size: float, color: Color) -> void:
	var up: Vector3 = (Basis(out.normalized(), rng.randf() * TAU) * (Vector3.UP if absf(out.normalized().y) < 0.8 else Vector3.RIGHT))
	var side: Vector3 = out.cross(up).normalized() * size * 0.45
	up = (up + out.normalized() * rng.randf_range(0.0, 0.7)).normalized() * size
	var n: Vector3 = (out.normalized() + Vector3.UP * 0.8).normalized()
	var tone: Color = color * rng.randf_range(0.7, 1.35)
	tone.a = 0.5
	var root: Vector3 = at - origin - up * 0.4
	TreeMeshes.flat_bough(green, root, root + up, side, n, tone, 2.0)


## All solid boxes and the roofs, without a node for each. `zero` = where the body stands.
func add_solids(body: StaticBody3D, zero := Vector3.ZERO) -> void:
	for i: int in box_places.size():
		var box := BoxShape3D.new()
		box.size = box_sizes[i]
		var holder: int = body.create_shape_owner(body)
		body.shape_owner_set_transform(holder, box_places[i].translated(-zero))
		body.shape_owner_add_shape(holder, box)
	RoofSolid.add_faces(body, roof_faces, Transform3D(Basis.IDENTITY, origin - zero))


## Turns the sketches into meshes. May run on a worker thread too.
## Without `with_base` the large shapes belong to a neighbour as well.
func finish(with_base: bool = true) -> void:
	if with_base and not base.is_empty():
		roof_faces = RoofSolid.faces_of(base, Transform3D(Basis.IDENTITY, origin))
		meshes.append(base.commit())
	if not near.is_empty():
		near_mesh = near.commit()
		meshes.append(near_mesh)
	if not green.is_empty():
		leaf_mesh = green.commit()
	base = null
	near = null
	green = null
