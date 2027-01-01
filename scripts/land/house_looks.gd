class_name HouseLooks
extends RefCounted
## How the buildings of RealHouses look: a few simple shapes and colours, chosen by kind, size, place and chance, for
## each house always the same. One draw call for each shape in a square. Any core may ask.

enum Look { GABLE, TALL, FLAT, SPIRE, ROUND, GLASS }
## Shares of the height up to the eaves, for each look.
const EAVES: Array[float] = [0.60, 0.80, 1.0, 0.62, 1.0, 1.0]
## Metres from the eye: there the lit windows of a house become one point.
const LAMPS_FROM := Vector2(220.0, 750.0)
## So deep it stands in the ground, metres: slopes are drawn coarser with distance.
const INTO_GROUND: float = 0.5
## Houses this high have a steeper share of wall.
const TALL_FROM: float = 10.5
## Larger ones have no gable, square metres.
const FLAT_FROM: float = 520.0
## Of the others in towns so many are flat.
const FLAT_SHARE: float = 0.28
## Above this many metres mountain houses of wood begin, and there most are.
const TIMBER_FROM: float = 750.0
const TIMBER_FULL: float = 1350.0

const PLASTER: Array[Color] = [Color(0.572, 0.546, 0.486), Color(0.599, 0.586, 0.553), Color(0.566, 0.493, 0.360), Color(0.533, 0.439, 0.333), Color(0.493, 0.506, 0.480), Color(0.572, 0.526, 0.439)]
const TIMBER: Array[Color] = [Color(0.156, 0.088, 0.047), Color(0.208, 0.125, 0.068), Color(0.125, 0.073, 0.042), Color(0.250, 0.161, 0.094)]
const TILES: Array[Color] = [Color(0.235, 0.090, 0.045), Color(0.196, 0.078, 0.045), Color(0.269, 0.118, 0.062), Color(0.157, 0.084, 0.056), Color(0.134, 0.123, 0.118)]
const MOUNTAIN_ROOF: Array[Color] = [Color(0.138, 0.127, 0.116), Color(0.110, 0.094, 0.083), Color(0.165, 0.110, 0.077)]
const GRAVEL: Array[Color] = [Color(0.194, 0.190, 0.181), Color(0.226, 0.217, 0.199), Color(0.154, 0.172, 0.126)]
const HALL: Array[Color] = [Color(0.416, 0.422, 0.416), Color(0.357, 0.375, 0.393), Color(0.464, 0.452, 0.422)]
const STONE := Color(0.48, 0.45, 0.39)
const PANES := Color(0.38, 0.48, 0.48)
const STEEL := Color(0.48, 0.50, 0.50)

static var _meshes: Dictionary[Look, ArrayMesh] = {}
static var _lock := Mutex.new()


## 0-1, for one house always the same.
static func _chance(house: Vector3, salt: int) -> float:
	return float(hash(Vector3i(roundi(house.x * 4.0), roundi(house.z * 4.0), salt)) % 4096) / 4096.0


static func look_of(tile: RealHouses.Tile, i: int) -> Look:
	var size: Vector3 = tile.sizes[i]
	match tile.kinds[i]:
		RealHouses.Kind.SPIRE:
			return Look.SPIRE
		RealHouses.Kind.TANK, RealHouses.Kind.CHIMNEY:
			return Look.ROUND
		RealHouses.Kind.GLASS:
			return Look.GLASS
		RealHouses.Kind.HIGH, RealHouses.Kind.TOWER, RealHouses.Kind.OPEN:
			return Look.FLAT
		RealHouses.Kind.CHURCH, RealHouses.Kind.CHAPEL:
			return Look.GABLE
	if size.x * size.z > FLAT_FROM or tile.middles[i].y < TIMBER_FROM and _chance(tile.middles[i], 1) < FLAT_SHARE:
		return Look.FLAT
	return Look.TALL if size.y > TALL_FROM else Look.GABLE


static func put_up(node: Node3D, tile: RealHouses.Tile) -> void:
	var buffers: Dictionary[Look, PackedFloat32Array] = {}
	var lit: Array[Transform3D] = []
	for i: int in tile.count:
		var at: Vector3 = tile.middles[i]
		var size: Vector3 = tile.sizes[i]
		var look: Look = look_of(tile, i)
		var colors: Array[Color] = _colors(tile, i, look)
		var turn: float = tile.turns[i]
		var c: float = cos(turn)
		var s: float = sin(turn)
		if not buffers.has(look):
			buffers[look] = PackedFloat32Array()
		buffers[look].append_array([c * size.x, 0.0, s * size.z, at.x, 0.0, size.y, 0.0, at.y - INTO_GROUND, -s * size.x, 0.0, c * size.z, at.z,
				colors[0].r, colors[0].g, colors[0].b, 1.0 if tile.kinds[i] == RealHouses.Kind.HOUSE or tile.kinds[i] == RealHouses.Kind.HIGH else 0.0,
				colors[1].r, colors[1].g, colors[1].b, _chance(at, 5)])
		if size.x * size.z > 60.0 and look != Look.GLASS and look != Look.ROUND:
			lit.append(Transform3D(Basis.from_scale(size), at))
	for look: Look in buffers:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = _mesh(look)
		many.instance_count = buffers[look].size() / 20
		many.buffer = buffers[look]
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(shown)
	if not lit.is_empty():
		node.add_child(TownLights.new(lit, true, LAMPS_FROM))


## Walls and roof.
static func _colors(tile: RealHouses.Tile, i: int, look: Look) -> Array[Color]:
	var at: Vector3 = tile.middles[i]
	var size: Vector3 = tile.sizes[i]
	var wall: Color
	var roof: Color
	match tile.kinds[i]:
		RealHouses.Kind.CHURCH, RealHouses.Kind.CHAPEL, RealHouses.Kind.SPIRE:
			return [PLASTER[1], TILES[int(_chance(at, 3) * 1.99) + 3 * int(tile.kinds[i] == RealHouses.Kind.SPIRE)]]
		RealHouses.Kind.GLASS:
			return [PANES, PANES * 1.1]
		RealHouses.Kind.TANK, RealHouses.Kind.CHIMNEY:
			return [STEEL, STEEL * 0.85]
		RealHouses.Kind.TOWER:
			return [STONE, GRAVEL[0]]
		RealHouses.Kind.OPEN:
			return [TIMBER[1] * 1.2, GRAVEL[int(_chance(at, 3) * 2.99)]]
	if smoothstep(TIMBER_FROM, TIMBER_FULL, at.y) * 0.85 > _chance(at, 2) or size.x * size.z < 45.0 and _chance(at, 2) < 0.6:
		wall = TIMBER[int(_chance(at, 4) * 3.99)]
	elif size.x * size.z > 1300.0 and size.y < 12.0:
		wall = HALL[int(_chance(at, 4) * 2.99)]
	else:
		wall = PLASTER[int(_chance(at, 4) * 5.99)]
	if look == Look.FLAT:
		roof = GRAVEL[int(_chance(at, 3) * 2.99)]
	elif at.y > TIMBER_FULL - 200.0:
		roof = MOUNTAIN_ROOF[int(_chance(at, 3) * 2.99)]
	else:
		roof = TILES[int(_chance(at, 3) * 4.99)]
	var tone: float = 0.88 + _chance(at, 6) * 0.24
	return [wall * tone, roof * tone]


## None within so many metres of zero, to each side: a place stands there with houses of its own. 0 = everywhere.
static func leave_out(half: float) -> void:
	for look: Look in Look.values():
		(_mesh(look).surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"left_out", half)


static func _mesh(look: Look) -> ArrayMesh:
	_lock.lock()
	if not _meshes.has(look):
		_meshes[look] = _make(look)
	var found: ArrayMesh = _meshes[look]
	_lock.unlock()
	return found


## One metre in every direction. UV: x 1 = roof, y 1 = with windows (the colours belong to each house).
static func _make(look: Look) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var eaves: float = EAVES[look]
	var wall := Vector2(0, 0 if look in [Look.ROUND, Look.GLASS, Look.SPIRE] else 1)
	var roof := Vector2(1, 0)
	if look == Look.ROUND:
		for k: int in 12:
			var a := Vector2.from_angle(TAU * k / 12.0) * 0.5
			var b := Vector2.from_angle(TAU * (k + 1) / 12.0) * 0.5
			_quad(tool, wall, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, 1, b.y), Vector3(a.x, 1, a.y))
			_quad(tool, roof, Vector3(a.x, 1, a.y), Vector3(b.x, 1, b.y), Vector3(0, 1, 0), Vector3(0, 1, 0))
	else:
		for s: float in [-0.5, 0.5]:
			_quad(tool, wall, Vector3(s, 0, -s), Vector3(s, 0, s), Vector3(s, eaves, s), Vector3(s, eaves, -s))
			_quad(tool, wall, Vector3(s, 0, s), Vector3(-s, 0, s), Vector3(-s, eaves, s), Vector3(s, eaves, s))
			if look == Look.SPIRE:
				_quad(tool, roof, Vector3(s, eaves, -s), Vector3(s, eaves, s), Vector3(0, 1, 0), Vector3(0, 1, 0))
				_quad(tool, roof, Vector3(s, eaves, s), Vector3(-s, eaves, s), Vector3(0, 1, 0), Vector3(0, 1, 0))
			elif eaves < 1.0:
				# The gable has no windows, and the roof stands out a little.
				_quad(tool, Vector2.ZERO, Vector3(s, eaves, s), Vector3(-s, eaves, s), Vector3(0, 1, s), Vector3(0, 1, s))
				var out: float = 0.56 / 0.5
				var low: float = eaves - (out - 1.0) * (1.0 - eaves)
				_quad(tool, roof, Vector3(s * out, low, -s * out), Vector3(s * out, low, s * out), Vector3(0, 1.02, s * out), Vector3(0, 1.02, -s * out))
		if eaves >= 1.0:
			_quad(tool, roof, Vector3(-0.5, 1, 0.5), Vector3(0.5, 1, 0.5), Vector3(0.5, 1, -0.5), Vector3(-0.5, 1, -0.5))
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/real_house.gdshader")
	tool.set_material(paint)
	return tool.commit()


static func _quad(tool: SurfaceTool, marks: Vector2, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tool.set_uv(marks)
	for point: Vector3 in ([a, c, b] if c == d else [a, c, b, a, d, c]):
		tool.add_vertex(point)
