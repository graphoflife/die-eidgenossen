class_name KitNave
extends Node3D
## The inside of a chapel or church of the kit: slabs, a boarded barrel vault, benches,
## altar, candles, paintings, coloured glass, bell rope. All of it follows from the measures.
## Origin: middle of the nave on the floor, +z = door side.

const LIME := Color(0.72, 0.625, 0.47, 1.0)
const SLAB := Color(0.300, 0.280, 0.235, 1.0)
const STONE := Color(0.43, 0.40, 0.335, 1.0)
const LINEN := Color(0.50, 0.46, 0.38, 0.35)
const CLAY := Color(0.095, 0.045, 0.026, 0.35)
const WAX := Color(0.62, 0.52, 0.33, 0.0)
const IRON := Color(0.055, 0.048, 0.042, 0.0)
const AISLE: float = 1.20             ## free way in the middle, metres
const ROW: float = 0.84               ## from bench to bench
const STEP: float = 0.14              ## the altar stands so much higher
const CHOIR: float = 0.27             ## share of the length that belongs to the altar
const VAULT_PARTS: int = 11
const SKIRT: float = 1.02             ## height of the painted cloth on the walls

## Width, height of the walls, length.
var room := Vector3(4.56, 3.0, 7.16)
var vault: float = 1.5
## Walls with their holes as seen from outside: {turn, out, holes}; heights from the floor.
var walls: Array[Dictionary] = []
## Where the bell hangs, seen from the origin.
var bell := Vector3(0, 6.8, 2.2)
var luck: int = 1

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _brush := HouseBrush.new()
var _body := StaticBody3D.new()


## Places for stories, seen from the origin.
static func spots(size: Vector3) -> Dictionary:
	var back: float = -size.z * 0.5
	return {"inside": Vector3(0, 0, size.z * 0.5 - 1.3), "altar": Vector3(0, STEP + 1.0, back + 0.72), "before_altar": Vector3(0, STEP, back + size.z * CHOIR - 0.35),
		"candles": Vector3(size.x * 0.5 - 0.55, STEP, back + 1.25), "rope": Vector3(0.62, 0, size.z * 0.5 - 0.95)}


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = luck
	# Whole plaster: no rain and no street splashes it in here.
	_sketch.begin_house(-5.0, 1.0)
	_brush.base = _sketch
	_brush.near = _sketch
	_brush.fine = _sketch
	_brush.rng = _rng
	add_child(_body)
	_walls()
	_vault()
	_floor()
	_benches()
	_altar(spots(room).altar * Vector3(1, 0, 1) + Vector3.UP * STEP)
	_candles(spots(room).candles)
	_paintings()
	BuildingParts.add_mesh(self, _sketch)
	var rope := BellRope.new()
	rope.position = spots(room).rope
	rope.long = room.y + vault * 0.9
	rope.bell = bell - rope.position
	add_child(rope)
	_air()


func _walls() -> void:
	for wall: Dictionary in walls:
		var out: float = wall.out
		var wide: float = room.x if absf((wall.turn as Basis).z.z) > 0.5 else room.z
		var mirrored: Array[WallHole] = []
		for hole: WallHole in wall.holes:
			mirrored.push_front(WallHole.make(-hole.x, hole.y, hole.w, hole.h, hole.rise))
		var on: HouseBrush = _brush.seen_from(Transform3D((wall.turn as Basis) * Basis(Vector3.UP, PI), Vector3.ZERO))
		on.wall(-wide * 0.5, wide * 0.5, 0.0, room.y + 0.02, -out, mirrored, 0.0, LIME, LIME)
		if wide == room.x:
			_lunette(on, -out)
		for hole: WallHole in mirrored:
			if hole.y > 0.5:
				on.block(Vector3(hole.x, hole.y - 0.05, -out - 0.12), Vector3(hole.w + 0.10, 0.09, 0.34), STONE)


## The half round of wall under the vault.
func _lunette(on: HouseBrush, z: float) -> void:
	for i: int in VAULT_PARTS:
		var a: Vector2 = _arch(float(i) / VAULT_PARTS)
		var b: Vector2 = _arch(float(i + 1) / VAULT_PARTS)
		on.face(_sketch, Vector3(a.x, room.y, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, room.y, z), Vector3.BACK, LIME)


## Along the vault from left to right, 0 to 1.
func _arch(share: float) -> Vector2:
	var angle: float = PI * (1.0 - share)
	return Vector2(cos(angle) * room.x * 0.5, room.y + sin(angle) * vault)


func _vault() -> void:
	for i: int in VAULT_PARTS:
		var a: Vector2 = _arch(float(i) / VAULT_PARTS)
		var b: Vector2 = _arch(float(i + 1) / VAULT_PARTS)
		var turn := Basis(Vector3.BACK, (b - a).angle())
		var out: Vector3 = turn.y
		var middle := Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0)
		var wide: float = a.distance_to(b)
		_sketch.box(middle + out * 0.03, Vector3(wide + 0.02, 0.05, room.z), BuildingParts.shade(BuildingParts.PLANK * 1.05, _rng, 0.14), turn)
		# A strip over every joint, as carpenters do.
		_sketch.box(Vector3(a.x, a.y, 0) - out * 0.005, Vector3(0.07, 0.035, room.z), BuildingParts.LOG, turn)
		for rib: float in [-0.5, -0.17, 0.17, 0.5]:
			_sketch.box(middle - out * 0.035 + Vector3(0, 0, rib * (room.z - 0.16)), Vector3(wide + 0.05, 0.13, 0.16), BuildingParts.LOG, turn)
	for side: float in [-1.0, 1.0]:
		_sketch.box(Vector3(side * (room.x * 0.5 - 0.06), room.y, 0), Vector3(0.16, 0.18, room.z), BuildingParts.LOG)
	for z: float in [-0.17, 0.17]:
		_sketch.box(Vector3(0, room.y + 0.02, z * (room.z - 0.16)), Vector3(room.x, 0.16, 0.16), BuildingParts.LOG)


func _floor() -> void:
	_sketch.box(Vector3(0, -0.06, 0), Vector3(room.x, 0.04, room.z), SLAB * Color(0.4, 0.4, 0.4, 1.0))
	var rows: int = roundi(room.z / 0.85)
	var deep: float = room.z / rows
	for row: int in rows:
		var x: float = -room.x * 0.5
		while x < room.x * 0.5 - 0.01:
			var next: float = minf(x + _rng.randf_range(0.62, 1.05), room.x * 0.5)
			if room.x * 0.5 - next < 0.35:
				next = room.x * 0.5
			_sketch.box(Vector3((x + next) * 0.5, -0.03, (row + 0.5) * deep - room.z * 0.5), Vector3(next - x - 0.016, 0.06, deep - 0.016), StoneWork.tone(SLAB, _rng, 0.14))
			x = next
	# The step before the altar.
	var long: float = room.z * CHOIR
	var back: float = -room.z * 0.5
	var flags: int = roundi(room.x / 0.8)
	for i: int in flags:
		for k: int in 2:
			_sketch.box(Vector3(((i + 0.5) / flags - 0.5) * room.x, STEP * 0.5, back + long * (0.25 + 0.5 * k)), Vector3(room.x / flags - 0.012, STEP, long * 0.5 - 0.012), StoneWork.tone(SLAB * Color(1.15, 1.15, 1.15, 1.0), _rng, 0.10))
	BuildingParts.add_box(_body, Vector3(0, STEP * 0.5, back + long * 0.5), Vector3(room.x, STEP, long))


func _benches() -> void:
	const SEAT: float = 0.45
	var long: float = (room.x - AISLE) * 0.5 - 0.06
	var z: float = -room.z * (0.5 - CHOIR) + 0.95
	while z < room.z * 0.5 - 1.75:
		for side: float in [-1.0, 1.0]:
			var x: float = side * (AISLE + long) * 0.5
			var wood: Color = BuildingParts.shade(BuildingParts.PLANK * 1.1, _rng, 0.12)
			_sketch.box(Vector3(x, SEAT - 0.025, z), Vector3(long, 0.05, 0.30), wood)
			_sketch.box(Vector3(x, 0.80, z + 0.19), Vector3(long, 0.16, 0.035), wood)
			for end: float in [-0.5, 0.5]:
				_sketch.box(Vector3(x + end * (long - 0.07), 0.46, z + 0.17), Vector3(0.07, 0.92, 0.07), BuildingParts.LOG)
				_sketch.box(Vector3(x + end * (long - 0.07), SEAT * 0.5, z), Vector3(0.06, SEAT, 0.28), BuildingParts.LOG)
			BuildingParts.add_box(_body, Vector3(x, SEAT * 0.5, z), Vector3(long, SEAT, 0.30))
			BuildingParts.add_box(_body, Vector3(x, 0.45, z + 0.18), Vector3(long, 0.90, 0.06))
			add_child(RestSeat.new(Vector3(x, 0, z), Vector3(0, 0, -1), long - 0.2, SEAT))
		z += ROW


func _altar(foot: Vector3) -> void:
	var wide: float = clampf(room.x * 0.36, 1.4, 2.6)
	_sketch.box(foot + Vector3(0, 0.45, 0), Vector3(wide, 0.90, 0.64), StoneWork.tone(STONE, _rng, 0.05))
	_sketch.box(foot + Vector3(0, 0.94, 0), Vector3(wide + 0.18, 0.09, 0.78), STONE)
	_sketch.box(foot + Vector3(0, 0.99, 0), Vector3(wide - 0.22, 0.012, 0.80), LINEN)
	_sketch.box(foot + Vector3(0, 0.89, 0.397), Vector3(wide - 0.22, 0.21, 0.012), LINEN)
	for i: int in 9:
		_sketch.box(foot + Vector3((i - 4) * (wide - 0.32) / 9.0, 0.83, 0.405), Vector3(0.045, 0.045, 0.006), Color(0.20, 0.055, 0.035, 0.35), Basis(Vector3.BACK, PI * 0.25))
	BuildingParts.add_box(_body, foot + Vector3(0, 0.5, 0), Vector3(wide + 0.1, 1.0, 0.74))
	# A plain cross of dark wood.
	_sketch.box(foot + Vector3(0, 1.04, -0.12), Vector3(0.26, 0.09, 0.18), BuildingParts.LOG)
	_sketch.box(foot + Vector3(0, 1.40, -0.12), Vector3(0.055, 0.70, 0.045), BuildingParts.LOG)
	_sketch.box(foot + Vector3(0, 1.54, -0.12), Vector3(0.36, 0.055, 0.045), BuildingParts.LOG)
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = foot + Vector3(side * (wide * 0.5 - 0.32), 1.0, -0.06)
		_sketch.stick(at, at + Vector3.UP * 0.03, 0.075, 0.06, 10, Color(0.16, 0.115, 0.05, 0.0), true)
		_sketch.stick(at + Vector3.UP * 0.03, at + Vector3.UP * 0.18, 0.018, 0.026, 8, Color(0.16, 0.115, 0.05, 0.0))
		_candle(at + Vector3.UP * 0.18, 0.20)
		_flame(at + Vector3.UP * 0.385, 2.8, 0.55)
	# Somebody brought flowers.
	var jug: Vector3 = foot + Vector3(-0.36, 0.996, 0.12)
	Turned.jug(_sketch, jug, CLAY, 2.6)
	for i: int in 11:
		var way := Vector3(_rng.randf_range(-0.13, 0.13), _rng.randf_range(0.17, 0.30), _rng.randf_range(-0.11, 0.11))
		var top: Vector3 = jug + Vector3.UP * 0.20 + way
		_sketch.stick(jug + Vector3.UP * 0.20, top, 0.004, 0.003, 4, Color(0.09, 0.15, 0.04, 0.35))
		_sketch.disc(top, (way + Vector3(0, 0.1, 0.25)).normalized(), 0.030, 7, [Color(0.60, 0.40, 0.05, 0.35), Color(0.10, 0.12, 0.46, 0.35), Color(0.62, 0.60, 0.54, 0.35)][i % 3])


func _candle(foot: Vector3, high: float) -> void:
	_sketch.stick(foot, foot + Vector3.UP * high, 0.019, 0.017, 8, WAX, true)


func _flame(at: Vector3, reach: float, energy: float) -> void:
	var flame := RanftLamp.new()
	flame.position = at
	flame.is_candle = true
	flame.reach = reach
	flame.energy = energy
	flame.from_hour = 0.0
	flame.until_hour = 24.0
	add_child(flame)


## An iron stand with the candles that people have lit; one light for all of them.
func _candles(foot: Vector3) -> void:
	_sketch.stick(foot, foot + Vector3.UP * 1.0, 0.022, 0.018, 7, IRON)
	for i: int in 3:
		var way: Vector3 = Vector3(0.24, 0, 0).rotated(Vector3.UP, TAU * i / 3.0)
		_sketch.stick(foot + way, foot + Vector3.UP * 0.22, 0.016, 0.016, 6, IRON)
	BuildingParts.add_box(_body, foot + Vector3.UP * 0.55, Vector3(0.44, 1.1, 0.44))
	var flames := SurfaceTool.new()
	flames.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Vector2 in [Vector2(0.25, 0.92), Vector2(0.12, 1.08)]:
		var count: int = 8 if ring.x > 0.2 else 4
		for i: int in count:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count)
			var next := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / count)
			_sketch.stick(foot + way * ring.x + Vector3.UP * ring.y, foot + next * ring.x + Vector3.UP * ring.y, 0.013, 0.013, 5, IRON)
			if i * 2 < count:
				_sketch.stick(foot + way * ring.x + Vector3.UP * ring.y, foot - way * ring.x + Vector3.UP * ring.y, 0.009, 0.009, 5, IRON)
			if _rng.randf() < 0.22:
				continue
			var high: float = _rng.randf_range(0.05, 0.17)
			var at: Vector3 = foot + way * ring.x + Vector3.UP * (ring.y + 0.01)
			_candle(at, high)
			_add_flame(flames, at + Vector3.UP * (high + 0.035))
	var shown := MeshInstance3D.new()
	shown.mesh = flames.commit()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.78, 0.42)
	glow.emission_enabled = true
	glow.emission = RanftLamp.LIGHT
	glow.emission_energy_multiplier = 5.0
	shown.material_override = glow
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	_flame(foot + Vector3.UP * 1.30, 4.6, 1.5)


static func _add_flame(into: SurfaceTool, at: Vector3) -> void:
	const RINGS: Array[Vector2] = [Vector2(0.0, -0.026), Vector2(0.012, -0.010), Vector2(0.009, 0.012), Vector2(0.0, 0.044)]
	for k: int in 3:
		for i: int in 6:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
			var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 6.0)
			var low: Vector2 = RINGS[k]
			var high: Vector2 = RINGS[k + 1]
			for corner: Vector3 in [a * low.x + Vector3.UP * low.y, a * high.x + Vector3.UP * high.y, b * high.x + Vector3.UP * high.y,
					a * low.x + Vector3.UP * low.y, b * high.x + Vector3.UP * high.y, b * low.x + Vector3.UP * low.y]:
				into.add_vertex(at + corner)


## Sky, sun and mountains behind the altar, a painted cloth along the walls.
func _paintings() -> void:
	const LOWEST: float = 1.22
	var back: float = -room.z * 0.5 + 0.012
	var picture := SurfaceTool.new()
	picture.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in VAULT_PARTS:
		var a: Vector2 = _arch(float(i) / VAULT_PARTS)
		var b: Vector2 = _arch(float(i + 1) / VAULT_PARTS)
		_painted(picture, Vector3(a.x, LOWEST, back), Vector3(a.x, a.y, back), Vector3(b.x, b.y, back), Vector3(b.x, LOWEST, back), Vector2(a.x, 0), Vector2(b.x, 0), LOWEST)
	_show_painting(picture, 0, Vector2(room.x, room.y + vault - LOWEST))
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (room.x * 0.5 - 0.012)
		var half: float = room.z * 0.5
		_painted(cloth, Vector3(x, 0, -side * half), Vector3(x, SKIRT, -side * half), Vector3(x, SKIRT, side * half), Vector3(x, 0, side * half), Vector2(0, 0), Vector2(room.z, 0), 0.0)
	_painted(cloth, Vector3(-room.x * 0.5, 0, back), Vector3(-room.x * 0.5, SKIRT, back), Vector3(room.x * 0.5, SKIRT, back), Vector3(room.x * 0.5, 0, back), Vector2(0, 0), Vector2(room.x, 0), 0.0)
	_show_painting(cloth, 1, Vector2(room.z, SKIRT))


## a, b, c, d: lower left, upper left, upper right, lower right as one sees it. UV in metres.
static func _painted(into: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, left: Vector2, right: Vector2, zero: float) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	for corner: Array in [[a, left.x], [b, left.x], [c, right.x], [a, left.x], [c, right.x], [d, right.x]]:
		into.set_normal(n)
		into.set_uv(Vector2(corner[1], (corner[0] as Vector3).y - zero))
		into.add_vertex(corner[0])


func _show_painting(made: SurfaceTool, what: int, size: Vector2) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = made.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/wall_painting.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"what", what)
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"luck", fposmod(luck * 0.137, 1.0))
	shown.material_override = material
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


## No rain and no fog in here, dim light, colours where the sun meets the glass.
func _air() -> void:
	var heart := Vector3(0, (room.y + vault) * 0.5, 0)
	var zone := RoomZone.new()
	zone.name = "Room"
	zone.size = Vector3(room.x + 0.3, room.y + vault + 0.1, room.z + 0.3)
	zone.position = heart
	add_child(zone)
	var light := RoomLight.new()
	light.room = zone.size
	light.share = 0.20
	light.glow = Color(0.020, 0.014, 0.008)
	light.position = heart
	add_child(light)
	var day := RoomDaylight.new()
	day.strength = 3.6
	var glass := ChurchGlass.new()
	glass.luck = luck
	for wall: Dictionary in walls:
		day.add_wall(wall.holes, wall.turn, wall.out)
		glass.add_wall(wall.holes, wall.turn, wall.out)
	add_child(day)
	add_child(glass)
