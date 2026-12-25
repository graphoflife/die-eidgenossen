extends PlantCells
## Trunks that the slide has carried along: some lie, most stand askew out of
## the mud, a few stumps are torn off where they grew.

@export var count: int = 620
## So steeply the trunks rise out of the ground, radians.
@export var rise := Vector2(0.06, 0.85)

const TRUNK: int = 0
const UPROOTED: int = 1
const SNAG: int = 2
const LONG: Array[float] = [10.0, 10.5, 0.0]
const THICK: float = 0.22
const LITTLE_MOSS: int = 13

var _trees: Dictionary[Vector2i, Array] = {}
var _land: GoldauAfterShape = TerrainShape.shared()


func _init() -> void:
	cell_size = 64.0
	reach = 420.0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_lay_out()
	super()
	# All at once: they are few, and a bare field shows every one that is missing.
	for cell: int in _row * _row:
		_started[cell] = 1
		_plan(cell)
		_plant_cell(cell)


func _make_meshes() -> Array[ArrayMesh]:
	_shadow_kinds = [TRUNK, UPROOTED, SNAG]
	return [DeadWoodMeshes.fresh_trunk(), DeadWoodMeshes.uprooted(), DeadWoodMeshes.snag()]


func _fill_cell(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	for tree: Array in _trees.get(Vector2i((from / cell_size).round()), []):
		_add(into, tree[0], tree[1], Color(rng.randf_range(0.8, 1.2), rng.randf_range(0.9, 1.05), rng.randf(), LITTLE_MOSS))


func _lay_out() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2091806
	var body := StaticBody3D.new()
	for i: int in count:
		var at := Vector2(rng.randf_range(-500, 500), rng.randf_range(-500, 500))
		var kind: int = [TRUNK, TRUNK, UPROOTED, SNAG][rng.randi() % 4]
		if rng.randf() > _land.bare_at(at.x, at.y) or _land.is_wet(at.x, at.y, 0.2) or at.distance_to(GoldauAfterPlan.CROSS) < 14.0:
			continue
		var size: float = rng.randf_range(0.8, 1.6)
		if kind == SNAG:
			size *= 0.55
		var flat := Vector2.from_angle(rng.randf() * TAU)
		var end: Vector2 = at + flat * LONG[kind] * size
		if minf(_land.trodden_distance(at.x, at.y), _land.trodden_distance(end.x, end.y)) < 3.5 or _land.trodden_distance((at.x + end.x) * 0.5, (at.y + end.y) * 0.5) < 3.5 \
				or minf(_land.building_distance(at.x, at.y), _land.building_distance(end.x, end.y)) < 6.0:
			continue
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		if kind != SNAG:
			var ground: float = (_land.height_at(end.x, end.y) - _land.height_at(at.x, at.y)) / (LONG[kind] * size)
			var along: Vector3 = Vector3(flat.x, ground + lerpf(rise.x, rise.y, pow(rng.randf(), 2.0)), flat.y).normalized()
			var side: Vector3 = along.cross(Vector3.UP).normalized()
			turn = Basis(along, side.cross(along), side)
		var foot: Vector3 = _land.on_ground(at, -0.15)
		var key := Vector2i((at / cell_size).floor())
		(_trees.get_or_add(key, []) as Array).append([kind, Transform3D(turn.scaled_local(Vector3.ONE * size), foot)])
		var form := CapsuleShape3D.new()
		form.radius = THICK * size
		form.height = LONG[kind] * size if kind != SNAG else 3.0 * size
		var holder: int = body.create_shape_owner(body)
		var line: Vector3 = turn.x if kind != SNAG else turn.y
		var across: Vector3 = turn.z
		body.shape_owner_set_transform(holder, Transform3D(Basis(line.cross(across), line, across), foot + line * form.height * 0.5))
		body.shape_owner_add_shape(holder, form)
	add_child(body)
