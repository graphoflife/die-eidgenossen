class_name DeadWood
extends PlantCells
## Draws the lying trunks, stumps and driftwood of dead_wood_plan.gd and lets
## people bump into the big ones.

## Numbers for the shader: how mossy each kind is, see foliage.gdshader.
const LITTLE_MOSS: int = 13
const MOSSY: int = 14
const BLEACHED: int = 15
const SURFACES: Array[int] = [MOSSY, LITTLE_MOSS, LITTLE_MOSS, LITTLE_MOSS, MOSSY, LITTLE_MOSS, BLEACHED, LITTLE_MOSS]
## Thick enough to stop the player: half thickness of the lying trunk, metres.
const SOLID: Dictionary = {DeadWoodPlan.OLD_TRUNK: 0.24, DeadWoodPlan.FRESH_TRUNK: 0.20, DeadWoodPlan.UPROOTED: 0.24}
const ROOT_WALL: float = 1.15

var _bodies: Array[RID] = []
var _shapes: Array[Shape3D] = []


func _init() -> void:
	cell_size = DeadWoodPlan.CELL
	reach = 115.0


func _exit_tree() -> void:
	super()
	for body: RID in _bodies:
		PhysicsServer3D.free_rid(body)
	_bodies.clear()


func _make_meshes() -> Array[ArrayMesh]:
	_shadow_kinds = [DeadWoodPlan.OLD_TRUNK, DeadWoodPlan.FRESH_TRUNK, DeadWoodPlan.UPROOTED, DeadWoodPlan.SNAG]
	return [DeadWoodMeshes.old_trunk(), DeadWoodMeshes.fresh_trunk(), DeadWoodMeshes.uprooted(), DeadWoodMeshes.snag(),
		DeadWoodMeshes.stump(), DeadWoodMeshes.branch(), DeadWoodMeshes.driftwood(), DeadWoodMeshes.brushwood()]


func _fill_cell(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	for site: DeadWoodPlan.Site in DeadWoodPlan.sites(Vector2i((from / cell_size).round()), _shape):
		var foot: Vector3 = _ground(site.at)
		var along: Vector3 = Vector3(site.way.x, 0, site.way.y)
		var up: Vector3 = _shape.normal_at(site.at.x, site.at.y)
		if DeadWoodPlan.LENGTHS.has(site.kind):
			along = (_ground(site.end()) - foot).normalized()
		elif site.kind == DeadWoodPlan.SNAG or site.kind == DeadWoodPlan.STUMP:
			up = Vector3.UP
		else:
			along = (along - up * along.dot(up)).normalized()
		up = (up - along * up.dot(along)).normalized()
		var turn := Basis(along, up, along.cross(up)).scaled_local(Vector3.ONE * site.size)
		_add(into, site.kind, Transform3D(turn, foot - Vector3.UP * 0.05), Color(rng.randf_range(0.82, 1.18), rng.randf_range(0.92, 1.08), rng.randf(), SURFACES[site.kind]))


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, DrawnGround.near_height(_shape, at), at.y)


func _plant_cell(cell: int) -> void:
	_make_solid(_found[cell])
	super(cell)


func _make_solid(found: Array) -> void:
	var body: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	for kind: int in SOLID:
		for place: Transform3D in found[kind][0]:
			var size: float = place.basis.x.length()
			var long: float = float(DeadWoodPlan.LENGTHS[kind]) * size
			var capsule := CapsuleShape3D.new()
			capsule.radius = float(SOLID[kind]) * size
			capsule.height = long
			var along: Vector3 = place.basis.x / size
			var up: Vector3 = place.basis.y / size
			# A capsule stands along Y.
			_add_shape(body, capsule, Transform3D(Basis(up, along, up.cross(along)), place.origin + along * long * 0.5 + up * float(SOLID[kind]) * 0.7))
			if kind == DeadWoodPlan.UPROOTED:
				var ball := SphereShape3D.new()
				ball.radius = ROOT_WALL * size
				_add_shape(body, ball, Transform3D(Basis.IDENTITY, place.origin + up * 0.4 * size))
	for kind: int in [DeadWoodPlan.SNAG, DeadWoodPlan.STUMP]:
		for place: Transform3D in found[kind][0]:
			var post := CapsuleShape3D.new()
			post.radius = 0.32 * place.basis.x.length()
			post.height = 2.0
			_add_shape(body, post, Transform3D(Basis.IDENTITY, place.origin + Vector3.UP * (0.3 if kind == DeadWoodPlan.SNAG else -0.45)))
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	_bodies.append(body)


func _add_shape(body: RID, shape: Shape3D, place: Transform3D) -> void:
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(body, shape.get_rid(), place)
