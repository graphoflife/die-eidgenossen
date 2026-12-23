class_name TrestleBridge
extends CoveredBridge
## Covered bridge as the woodcut of 1507 shows it: on a few wide trestles with
## crossed braces, boards up to the breast, an open band below low eaves of
## shingle. A row of single piles in the lake keeps strange boats away.

## Upright boards on both sides, up to here.
@export var parapet: float = 1.22
## Bays between two trestles; about eight metres, as far as such a beam carries.
@export var bays: int = 3
## Length of a trestle along the bridge.
@export var trestle: float = 2.3
@export var eaves_out: float = 0.72
@export var fence_gap: float = 1.7
@export var fence_away: float = 8.0
## The fence keeps this far from the middle of the water tower.
@export var fence_round: float = 11.0

const SHINGLES: Array[Color] = [Color(0.330, 0.285, 0.240, 0.5), Color(0.275, 0.220, 0.170, 0.5), Color(0.370, 0.325, 0.280, 0.5), Color(0.240, 0.185, 0.135, 0.5)]
const OLD_WOOD := Color(0.235, 0.140, 0.072, 0.0)
const HEAVY := Color(0.200, 0.105, 0.050, 0.0)

## State of one place: finished, without roof, only legs, burnt, nothing, in flames.
enum Work { DONE, DECK, LEGS, BURNT, NONE, BURNING }

const COAL := Color(0.022, 0.019, 0.017, 0.0)

## Asked with the share of the way, 0 to 1; empty = finished everywhere.
var work := Callable()
## A point on the side of the open lake; INF = no fence.
var lake := Vector2.INF
## What the fence goes around.
var around := Vector2.INF


func _init() -> void:
	pile_gap = bays
	bank = 2.6


func _ready() -> void:
	super()
	if lake != Vector2.INF:
		_fence()


func roof_lines() -> Array[Array]:
	return super() if not work.is_valid() else [] as Array[Array]


func _work_at(at: Vector3) -> Work:
	if not work.is_valid():
		return Work.DONE
	var spot := Vector2(at.x, at.z)
	var walked: float = 0.0
	var nearest: float = INF
	var here: float = 0.0
	for i: int in line.size() - 1:
		var foot: Vector2 = Geometry2D.get_closest_point_to_segment(spot, line[i], line[i + 1])
		if foot.distance_to(spot) < nearest:
			nearest = foot.distance_to(spot)
			here = walked + foot.distance_to(line[i])
		walked += line[i].distance_to(line[i + 1])
	return work.call(here / walked)


func _build_bay(a: Vector3, b: Vector3, on_land: bool) -> void:
	var turn := Basis.looking_at(b - a)
	match _work_at((a + b) * 0.5):
		Work.DONE:
			super(a, b, on_land)
		Work.DECK:
			_build_deck(a, b, turn)
			for side: float in [-1.0, 1.0]:
				_sketch.box((a + b) * 0.5 + turn.x * side * width * 0.5 - Vector3.UP * 0.26, Vector3(0.30, 0.34, a.distance_to(b) + 0.1), HEAVY, turn)
				# The first posts already stand, held by a slat.
				if _rng.randf() < 0.6:
					_sketch.box(a + turn.x * side * width * 0.5 + Vector3.UP * HEAD_ROOM * 0.5, Vector3(0.19, HEAD_ROOM, 0.19), BuildingParts.shade(HEAVY * 1.5, _rng), turn)
		Work.BURNING:
			_burning_bay(a, b, turn)
		Work.BURNT:
			pass # Only legs are left, see _burnt_legs.


## Boards and shingles are gone or going; the black frame still stands.
func _burning_bay(a: Vector3, b: Vector3, turn: Basis) -> void:
	_build_deck(a, b, turn)
	var middle: Vector3 = (a + b) * 0.5
	var long: float = a.distance_to(b)
	var up := Vector3.UP
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = turn.x * side * width * 0.5
		_sketch.box(middle + edge - up * 0.26, Vector3(0.30, 0.34, long + 0.1), COAL, turn)
		_sketch.box(middle + edge + up * HEAD_ROOM, Vector3(0.18, 0.20, long + 0.05), COAL, turn)
		_sketch.box(a + edge + up * HEAD_ROOM * 0.5, Vector3(0.17, HEAD_ROOM, 0.17), BuildingParts.shade(COAL, _rng, 0.3), turn)
		for i: int in 9:
			if _rng.randf() < 0.55:
				var high: float = parapet * _rng.randf_range(0.35, 1.0)
				_sketch.box(middle + edge + turn.z * ((i + 0.5) / 9.0 - 0.5) * long + up * (high - 0.38) * 0.5, Vector3(0.05, high + 0.38, long / 9.0 - 0.03), BuildingParts.shade(COAL * 1.6, _rng, 0.4), turn)
		var eaves: Vector3 = turn.x * side * (width * 0.5 + eaves_out) + up * (HEAD_ROOM + 0.16 - eaves_out * 0.8)
		var ridge: Vector3 = up * (HEAD_ROOM + 0.16 + width * 0.4)
		for t: float in [0.0, 0.5]:
			_sketch.stick(a.lerp(b, t) + eaves, a.lerp(b, t) + ridge, 0.07, 0.06, 4, COAL)
		if _rng.randf() < 0.28:
			TownParts.roof(_sketch, a + eaves, b + eaves, b + ridge, a + ridge, SHINGLES[3] * Color(0.35, 0.32, 0.30, 1.0))


## Black stumps of different height.
func _burnt_legs(at: Vector3, level: Vector3, right: Vector3, bed: float) -> void:
	var tops: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var foot := Vector3(at.x, bed - 0.6, at.z) + right * side * (width * 0.47 + 0.75) + level * end * trestle * 0.58
			var top := Vector3(at.x, at.y - 0.42, at.z) + right * side * width * 0.47 + level * end * trestle * 0.44
			top = foot.lerp(top, _rng.randf_range(0.80, 1.0))
			var wet: Vector3 = _on_leg(foot, top, _shape.water_line() + 0.25)
			_sketch.stick(foot, wet, 0.24, 0.22, 7, BuildingParts.shade(HEAVY * 0.6, _rng))
			_sketch.stick(wet, top, 0.21, 0.08, 7, BuildingParts.shade(COAL, _rng, 0.3))
			tops.append(top)
	if _rng.randf() < 0.7:
		_sketch.stick(tops[0], tops[2] - Vector3.UP * _rng.randf_range(0.0, 0.6), 0.12, 0.09, 5, COAL)
	if _rng.randf() < 0.5:
		_sketch.stick(tops[1], tops[2] - Vector3.UP * _rng.randf_range(0.4, 1.4), 0.09, 0.06, 4, COAL)
	# Here and there a long beam still lies on a leg; its other end has gone into the water.
	for top: Vector3 in [tops[1], tops[3]]:
		if _rng.randf() < 0.45:
			var end: Vector3 = top + level * _rng.randf_range(4.0, 6.5) + right * _rng.randf_range(-0.8, 0.8)
			end.y = _shape.water_line() - 0.5
			_sketch.stick(top - level * 0.7 + Vector3.UP * 0.12, end, 0.14, 0.06, 5, BuildingParts.shade(COAL, _rng, 0.3))


func _build_deck(a: Vector3, b: Vector3, turn: Basis) -> void:
	super(a, b, turn)
	if not work.is_valid():
		_plain.box((a + b) * 0.5 - Vector3.UP * 0.06, Vector3(width, 0.09, a.distance_to(b)), BuildingParts.OLD_LOG, turn)


## Boards, beams and roof without gaps between them.
func _build_plain_side(a: Vector3, b: Vector3, turn: Basis, out: Vector3, eaves: Vector3, ridge: Vector3, color: Color) -> void:
	var middle: Vector3 = (a + b) * 0.5 + out * width * 0.5
	var long: float = a.distance_to(b)
	_plain.box(middle + Vector3.UP * (parapet - 0.38) * 0.5 + out * 0.05, Vector3(0.12, parapet + 0.4, long), OLD_WOOD, turn)
	_plain.box(middle + Vector3.UP * (parapet + 0.03), Vector3(0.24, 0.10, long), HEAVY * 1.25, turn)
	_plain.box(middle + Vector3.UP * HEAD_ROOM, Vector3(0.20, 0.22, long), HEAVY, turn)
	_plain.box(a + out * width * 0.5 + Vector3.UP * HEAD_ROOM * 0.5, Vector3(0.19, HEAD_ROOM, 0.19), HEAVY * 1.15, turn)
	TownParts.roof(_plain, a + eaves, b + eaves, b + ridge, a + ridge, color)


func _build_side(a: Vector3, b: Vector3, turn: Basis, side: float) -> void:
	var up := Vector3.UP
	var out: Vector3 = turn.x * side
	var middle: Vector3 = (a + b) * 0.5
	var long: float = a.distance_to(b)
	var edge: Vector3 = out * width * 0.5
	# The long beam below, upright boards nailed on from outside, a broad rail.
	_sketch.box(middle + edge - up * 0.26, Vector3(0.30, 0.34, long + 0.1), HEAVY, turn)
	const BOARDS: int = 9
	for i: int in BOARDS:
		var at: Vector3 = middle + edge + out * 0.07 + turn.z * ((i + 0.5) / BOARDS - 0.5) * long
		var low: float = _rng.randf_range(-0.42, -0.34)
		_sketch.box(at + up * (parapet + low) * 0.5, Vector3(0.05, parapet - low, long / BOARDS - 0.012), BuildingParts.shade(OLD_WOOD, _rng, 0.26), turn)
	_sketch.box(middle + edge + up * (parapet + 0.03), Vector3(0.24, 0.10, long + 0.05), BuildingParts.shade(HEAVY * 1.25, _rng), turn)
	_sketch.box(middle + edge * 0.95 + up * 0.44, Vector3(0.10, 0.12, long + 0.05), HEAVY, turn)
	_sketch.box(a + edge + up * HEAD_ROOM * 0.5, Vector3(0.19, HEAD_ROOM, 0.19), BuildingParts.shade(HEAVY * 1.15, _rng), Basis(up, atan2(-turn.z.x, -turn.z.z)))
	BuildingParts.add_box(_body, middle + edge + up * 0.6, Vector3(0.2, 1.4, long + 0.1), turn)
	_sketch.box(middle + edge + up * HEAD_ROOM, Vector3(0.20, 0.22, long + 0.05), HEAVY, turn)
	_sketch.box(a + edge * 0.84 + up * (HEAD_ROOM - 0.24), Vector3(0.72, 0.12, 0.12), HEAVY, turn * Basis(Vector3.BACK, side * -0.8))
	# Roof: steep, far out and low.
	var steep: float = 0.80
	var top: float = HEAD_ROOM + 0.16
	var eaves: Vector3 = out * (width * 0.5 + eaves_out) + up * (top - eaves_out * steep)
	var ridge: Vector3 = up * (top + width * 0.5 * steep)
	var shingles: Color = BuildingParts.shade(SHINGLES[_rng.randi() % SHINGLES.size()], _rng, 0.12)
	TownParts.roof(_sketch, a + eaves, b + eaves, b + ridge, a + ridge, shingles)
	if not work.is_valid():
		_build_plain_side(a, b, turn, out, eaves, ridge, shingles)


## Four leaning legs, joined in the length and across by crossed braces.
func _build_piles(at: Vector3, along: Vector3) -> void:
	var bed: float = _shape.height_at(at.x, at.z)
	if bed > at.y - 1.0:
		return
	var level: Vector3 = Vector3(along.x, 0, along.z).normalized()
	var right: Vector3 = level.cross(Vector3.UP)
	var turn := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	var water: float = _shape.water_line()
	match _work_at(at):
		Work.NONE:
			return
		Work.BURNT:
			_burnt_legs(at, level, right, bed)
			return
	var high: float = at.y - 0.42
	var legs: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var top := Vector3(at.x, high, at.z) + right * side * width * 0.47 + level * end * trestle * 0.44
			var foot := Vector3(at.x, bed - 0.6, at.z) + right * side * (width * 0.47 + 0.75) + level * end * trestle * 0.58
			_sketch.stick(foot, top, 0.24, 0.19, 7, BuildingParts.shade(HEAVY * 0.9, _rng))
			if not work.is_valid():
				_plain.stick(foot, top, 0.24, 0.19, 4, HEAVY * 0.9)
			legs.append_array([_on_leg(foot, top, water - 0.15), _on_leg(foot, top, high - 0.15)])
		_sketch.box(Vector3(at.x, high + 0.02, at.z) + right * side * width * 0.47, Vector3(0.30, 0.26, trestle + 1.0), HEAVY, turn)
	for end: float in [-1.0, 1.0]:
		_sketch.box(Vector3(at.x, high - 0.20, at.z) + level * end * trestle * 0.44, Vector3(width + 0.9, 0.26, 0.26), HEAVY, turn)
	# legs: left back low, high, left front low, high, right back ..., right front ...
	for pair: Array in [[0, 3], [2, 1], [4, 7], [6, 5], [0, 5], [4, 1], [2, 7], [6, 3]]:
		_sketch.stick(legs[pair[0]], legs[pair[1]], 0.105, 0.105, 4, BuildingParts.shade(HEAVY * 1.2, _rng))
		if not work.is_valid():
			_plain.stick(legs[pair[0]], legs[pair[1]], 0.12, 0.12, 3, HEAVY * 1.2)


func _on_leg(foot: Vector3, top: Vector3, y: float) -> Vector3:
	return foot.lerp(top, clampf(inverse_lerp(foot.y, top.y, y), 0.0, 1.0))


## Single piles on the side of the lake, in a bow around the tower.
func _fence() -> void:
	var piles: Array[Transform3D] = []
	var course := PackedVector2Array()
	for i: int in line.size():
		var way: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var out: Vector2 = way.orthogonal()
		if out.dot(lake - line[i]) < 0.0:
			out = -out
		course.append(line[i] + out * fence_away)
	for at: Vector2 in GradedWay.even_steps(course, fence_gap):
		var spot: Vector2 = at
		if around != Vector2.INF and spot.distance_to(around) < fence_round:
			spot = around + (lake - around).normalized().slerp((spot - around).normalized(), 0.75) * fence_round
		spot += Vector2(_rng.randf_range(-0.22, 0.22), _rng.randf_range(-0.22, 0.22))
		if _shape.lake_distance(spot.x, spot.y) > -1.6 or _rng.randf() < 0.05:
			continue
		var bed: float = _shape.height_at(spot.x, spot.y) - 0.8
		var high: float = _shape.water_line() + _rng.randf_range(0.7, 1.35) - bed
		var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.0, 0.05))
		piles.append(Transform3D(lean * Basis.from_scale(Vector3(1.0, high, 1.0)), Vector3(spot.x, bed, spot.y)))
	var sketch := MeshSketch.new()
	sketch.stick(Vector3.ZERO, Vector3(0, 0.97, 0), 0.17, 0.15, 7, HEAVY * 1.05)
	sketch.stick(Vector3(0, 0.97, 0), Vector3.UP, 0.15, 0.03, 7, OLD_WOOD * 1.5)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	var holder: MeshInstance3D = BuildingParts.add_mesh(self, sketch)
	many.mesh = holder.mesh
	many.instance_count = piles.size()
	var fence := MultiMeshInstance3D.new()
	fence.multimesh = many
	fence.material_override = BuildingParts.material()
	holder.queue_free()
	add_child(fence)
	var post := CylinderShape3D.new()
	post.radius = 0.2
	post.height = 5.0
	var tops := PackedVector3Array()
	for i: int in piles.size():
		tops.append(piles[i] * Vector3(0, 0.985, 0))
		many.set_instance_transform(i, piles[i])
		var shape := CollisionShape3D.new()
		shape.shape = post
		shape.position = Vector3(piles[i].origin.x, _shape.water_line() - 1.4, piles[i].origin.z)
		_body.add_child(shape)
	_body.set_meta(&"pile_tops", tops)
