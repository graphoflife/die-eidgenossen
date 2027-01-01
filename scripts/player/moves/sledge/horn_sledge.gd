class_name HornSledge
extends Node3D
## A horn sledge: two long runners that sweep up into horns, all wood and rope.
## It stands on y = 0 and runs towards -z. The load lies on it in pieces that
## can fall off one by one.

enum Load {EMPTY, HAY, WOOD}

## Metres.
const HALF_TRACK: float = 0.34
const BACK: float = 1.12
const FRONT: float = -0.62
const DECK: float = 0.36
const RUNNER_WIDE: float = 0.075
## The horns from the snow to their end, y and z.
const HORN: Array[Vector2] = [Vector2(0.045, FRONT), Vector2(0.085, -0.84), Vector2(0.22, -1.02), Vector2(0.46, -1.10), Vector2(0.70, -1.05), Vector2(0.94, -0.95)]
## Where the hands hold the horns.
const GRIP := Vector3(0.375, 0.83, -0.995)
const HAY := Color(0.300, 0.275, 0.115, 0.35)
const ROPE := Color(0.330, 0.240, 0.130, 0.35)
## Where a bundle is tied, share of its length.
const TIED: Array[float] = [0.27, 0.73]
## Places of the pieces: aside, up, back.
const HAY_PLACES: Array[Vector3] = [Vector3(-0.33, DECK + 0.32, 0.38), Vector3(0.33, DECK + 0.32, 0.36), Vector3(-0.27, DECK + 0.84, 0.44), Vector3(0.29, DECK + 0.86, 0.40)]
const WOOD_PLACES: Array[Vector3] = [Vector3(-0.23, DECK + 0.13, 0.42), Vector3(0.02, DECK + 0.12, 0.46), Vector3(0.25, DECK + 0.13, 0.38), Vector3(-0.11, DECK + 0.34, 0.44), Vector3(0.14, DECK + 0.34, 0.40)]

var kind: Load
var pieces: Array[Node3D] = []
var _full: int = 0

static var _meshes: Dictionary[StringName, ArrayMesh] = {}


func _init(what: Load = Load.EMPTY) -> void:
	kind = what
	_show(self, &"sledge", _draw_sledge)
	var places: Array[Vector3] = []
	match kind:
		Load.HAY:
			places = HAY_PLACES
		Load.WOOD:
			places = WOOD_PLACES
	for i: int in places.size():
		var piece := Node3D.new()
		piece.position = places[i]
		var id: StringName = StringName("%d_%d" % [kind, i])
		_show(piece, id, (_draw_hay if kind == Load.HAY else _draw_log).bind(i))
		add_child(piece)
		pieces.append(piece)
	_full = pieces.size()


## How much of the load is still there, 0-1.
func share() -> float:
	return float(pieces.size()) / _full if _full > 0 else 0.0


func full() -> int:
	return _full


## Zero has moved, see WorldStream.
func shift(by: Vector3) -> void:
	global_position += by


## The topmost piece comes off; it stays in the world where it is.
func lose_piece() -> Node3D:
	if pieces.is_empty():
		return null
	var piece: Node3D = pieces.pop_back()
	piece.reparent(get_parent())
	return piece


static func _show(parent: Node3D, id: StringName, draw: Callable) -> void:
	if not _meshes.has(id):
		_meshes[id] = draw.call()
	var part := MeshInstance3D.new()
	part.mesh = _meshes[id]
	part.material_override = SkiGear.wood()
	parent.add_child(part)


# --- Shape --------------------------------------------------------------------------

static func _draw_sledge() -> ArrayMesh:
	var s := MeshSketch.new()
	var ash := Color(0.360, 0.225, 0.110, 0.0)
	var worn := Color(0.430, 0.290, 0.150, 0.0)
	for side: float in [-1.0, 1.0]:
		var x: float = side * HALF_TRACK
		# Runner of one grown piece: flat below, then bent up into the horn.
		s.box(Vector3(x, 0.045, (BACK + FRONT) * 0.5), Vector3(RUNNER_WIDE, 0.09, BACK - FRONT), ash)
		for i: int in HORN.size() - 1:
			var a: Vector2 = HORN[i]
			var b: Vector2 = HORN[i + 1]
			var out: float = side * 0.035
			s.stick(Vector3(x + out * i / 5.0, a.x, a.y), Vector3(x + out * (i + 1) / 5.0, b.x, b.y), 0.044 - 0.003 * i, 0.041 - 0.003 * i, 9, ash if i < 3 else worn, true)
		# Posts, pegged and tied.
		for z: float in [-0.42, 0.22, 0.86]:
			s.stick(Vector3(x, 0.06, z), Vector3(x * 0.92, DECK - 0.03, z), 0.036, 0.032, 8, ash)
			s.stick(Vector3(x * 0.96, 0.17, z), Vector3(x * 0.95, 0.215, z), 0.043, 0.043, 8, ROPE)
		# Rail on the posts and stakes that hold the load.
		s.stick(Vector3(x * 0.92, DECK, FRONT + 0.06), Vector3(x * 0.92, DECK + 0.01, BACK + 0.10), 0.030, 0.026, 8, ash, true)
		for z: float in [-0.12, 0.98]:
			s.stick(Vector3(x * 1.02, DECK - 0.06, z), Vector3(x * 1.26, DECK + 0.52, z + 0.02), 0.022, 0.016, 7, worn, true)
	for z: float in [-0.42, 0.22, 0.86]:
		s.stick(Vector3(-HALF_TRACK - 0.08, DECK - 0.035, z), Vector3(HALF_TRACK + 0.08, DECK - 0.03, z), 0.033, 0.030, 8, ash * 0.92, true)
	# The seat between the horns, and slats.
	s.box(Vector3(0, DECK + 0.025, -0.50), Vector3(0.62, 0.030, 0.20), worn)
	for i: int in 4:
		s.box(Vector3(-0.21 + 0.14 * i, DECK + 0.022, 0.32), Vector3(0.075, 0.022, 1.34), worn * (0.90 + 0.05 * (i % 3)))
	# A cross stick keeps the horns apart.
	s.stick(Vector3(-HALF_TRACK - 0.01, 0.40, -1.09), Vector3(HALF_TRACK + 0.01, 0.40, -1.09), 0.020, 0.020, 7, ash, true)
	return s.commit()


## A bundle of hay as long as a man's arms reach, tied twice: a lumpy heart
## under a coat of stalks.
static func _draw_hay(number: int) -> ArrayMesh:
	var s := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + number
	var lumps := FastNoiseLite.new()
	lumps.seed = 40 + number
	lumps.frequency = 1.5
	const RINGS: int = 14
	const SIDES: int = 16
	var rings: Array[PackedVector3Array] = []
	for i: int in RINGS + 1:
		var ring := PackedVector3Array()
		for k: int in SIDES:
			ring.append(_hay_skin(lumps, float(i) / RINGS, TAU * k / SIDES))
		rings.append(ring)
	for i: int in RINGS:
		for k: int in SIDES:
			var l: int = (k + 1) % SIDES
			s.quad(rings[i][k], rings[i][l], rings[i + 1][l], rings[i + 1][k], BuildingParts.shade(HAY * 0.72, rng, 0.16))
	# Stalks lie along the bundle, stick out where they like and hang over the ends.
	for i: int in 900:
		var t: float = rng.randf_range(0.0, 1.0)
		var turn: float = rng.randf() * TAU
		var from: Vector3 = _hay_skin(lumps, t, turn) * 0.985
		var to: Vector3 = _hay_skin(lumps, clampf(t + rng.randf_range(0.07, 0.19) * (1.0 if rng.randf() < 0.5 else -1.0), 0.0, 1.0), turn + rng.randf_range(-0.45, 0.45))
		var out := Vector3(cos(turn), sin(turn), 0)
		to += out * maxf(rng.randfn(0.012, 0.022), -0.004)
		if t < 0.06 or t > 0.94:
			to = from + Vector3(rng.randfn() * 0.07, rng.randf_range(-0.16, 0.03), rng.randf_range(0.03, 0.13) * signf(t - 0.5))
		s.stick(from, to, rng.randf_range(0.007, 0.012), 0.003, 3, BuildingParts.shade(HAY * rng.randf_range(0.85, 1.30), rng, 0.25))
	for t: float in TIED:
		for k: int in 18:
			var out: float = 1.03
			s.stick(_hay_skin(lumps, t, TAU * k / 18.0) * Vector3(out, out, 1), _hay_skin(lumps, t, TAU * (k + 1) / 18.0) * Vector3(out, out, 1), 0.012, 0.012, 5, ROPE)
	return s.commit()


## A point of the bundle: t along it 0-1, turn around it.
static func _hay_skin(lumps: FastNoiseLite, t: float, turn: float) -> Vector3:
	const LONG: float = 1.50
	const THICK: float = 0.35
	var end: float = pow(absf(t * 2.0 - 1.0), 5.0)
	var drawn_in: float = 0.0
	for tied: float in TIED:
		drawn_in = maxf(drawn_in, exp(-pow((t - tied) / 0.06, 2.0)))
	var wide: float = THICK * lerpf(1.0, 0.30, end) * (1.0 - 0.20 * drawn_in)
	if t <= 0.0 or t >= 1.0:
		wide = 0.02
	var at := Vector3(cos(turn) * 1.03, sin(turn) * 0.93, 0) * wide
	at *= 1.0 + 0.42 * lumps.get_noise_3d(at.x * 2.2, at.y * 2.2, t * LONG * 1.6)
	return at + Vector3(0.05 * sin(t * 4.0 + lumps.seed), -0.03 * end, (t - 0.5) * LONG)


static func _draw_log(number: int) -> ArrayMesh:
	var s := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + number
	var long: float = rng.randf_range(1.55, 1.95)
	var thick: float = rng.randf_range(0.105, 0.130)
	var bark: Color = BuildingParts.shade(Color(0.180, 0.118, 0.075, 0.0), rng, 0.2)
	s.cut_log(Vector3(0, 0, -long * 0.5), Vector3(rng.randf_range(-0.02, 0.02), 0.01, long * 0.5), thick, bark, BuildingParts.CUT_WOOD, 13)
	for i: int in 3:
		var turn: float = rng.randf() * TAU
		var z: float = rng.randf_range(-0.6, 0.6)
		var out := Vector3(cos(turn), sin(turn), 0.25)
		s.stick(Vector3(0, 0, z) + out * thick * 0.8, Vector3(0, 0, z) + out * (thick + 0.035), 0.026, 0.022, 6, BuildingParts.CUT_WOOD, true)
	return s.commit()
