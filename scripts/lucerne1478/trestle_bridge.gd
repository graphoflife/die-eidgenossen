class_name TrestleBridge
extends CoveredBridge
## Covered bridge as the woodcut of 1507 shows it: on a few wide trestles with
## crossed braces, boards up to the breast, an open band below low eaves of
## shingle. A row of single piles in the lake keeps strange boats away.

## Upright boards on both sides, up to here.
@export var parapet: float = 1.15
## On the side of the open lake the boards go higher: the bridge was a wall of the town.
@export var parapet_lake: float = 1.62
## The roof sinks so far between two trestles, and wanders so much along the way.
@export var sag: float = 0.055
@export var wander: float = 0.07
## Bays between two trestles; about eight metres, as far as such a beam carries.
@export var bays: int = 3
## Length of a trestle along the bridge.
@export var trestle: float = 2.3
@export var eaves_out: float = 0.72
@export var fence_gap: float = 1.7
@export var fence_away: float = 8.0
## The fence keeps this far from the middle of the water tower.
@export var fence_round: float = 11.0

const SHINGLES: Array[Color] = [Color(0.250, 0.228, 0.200, 0.5), Color(0.190, 0.158, 0.125, 0.5), Color(0.292, 0.268, 0.236, 0.5), Color(0.170, 0.160, 0.105, 0.5)]
## Outside sun and rain have turned the wood grey, inside it is still brown.
const OLD_WOOD := Color(0.178, 0.148, 0.115, 0.0)
const INSIDE := Color(0.235, 0.148, 0.082, 0.0)
const HEAVY := Color(0.132, 0.094, 0.062, 0.0)
const WET := Color(0.036, 0.042, 0.022, 0.0)
const PLANKS := Color(0.370, 0.262, 0.172, 0.0)
const STEEP: float = 0.80
const ROOF_FOOT: float = HEAD_ROOM + 0.16

## State of one place: finished, without roof, only legs, burnt, nothing, in flames.
enum Work { DONE, DECK, LEGS, BURNT, NONE, BURNING }

const COAL := Color(0.022, 0.019, 0.017, 0.0)

## Asked with the share of the way, 0 to 1; empty = finished everywhere.
var work := Callable()
## A point on the side of the open lake; INF = no fence.
var lake := Vector2.INF
## What the fence goes around.
var around := Vector2.INF

var _glimmer: ShaderMaterial


func _init() -> void:
	pile_gap = bays
	bank = 2.6
	tie_color = INSIDE * 0.72


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	super()
	if roofed and not work.is_valid():
		_add_glimmer()
	if lake != Vector2.INF:
		_fence()


## Light that the water throws up under the roof, and spots of sun on the planks.
func _add_glimmer() -> void:
	const FROM_POST: int = 14
	var bays_here: int = _points.size() - 1
	for start: int in range(0, bays_here, FROM_POST):
		var sheet := SurfaceTool.new()
		sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any: bool = false
		for i: int in range(start, mini(start + FROM_POST, bays_here)):
			if _is_on_land(_points[i]) or _is_on_land(_points[i + 1]):
				continue
			any = true
			var ridge: float = ROOF_FOOT + width * 0.5 * STEEP - 0.20
			var low: float = ROOF_FOOT - eaves_out * STEEP - 0.20
			for side: float in [-1.0, 1.0]:
				var out: float = side * (width * 0.5 + eaves_out - 0.05)
				_lay(sheet, _spot(i, out, low - _sunk(i) * 0.6), _spot(i + 1, out, low - _sunk(i + 1) * 0.6), _spot(i + 1, 0.0, ridge - _sunk(i + 1)), _spot(i, 0.0, ridge - _sunk(i)), Color(0, 0, 0))
				# The inner side of the boards.
				var x: float = side * (width * 0.5 - 0.11)
				_lay(sheet, _spot(i, x, 0.05), _spot(i + 1, x, 0.05), _spot(i + 1, x, 1.05), _spot(i, x, 1.05), Color(0, 0, 0), 1.0)
			var w: float = width * 0.5 - 0.15
			_lay(sheet, _spot(i, -w, 0.012), _spot(i + 1, -w, 0.012), _spot(i + 1, w, 0.012), _spot(i, w, 0.012), Color(1, HEAD_ROOM * 1.25 / 5.0, 0))
		if not any:
			continue
		var glimmer := MeshInstance3D.new()
		glimmer.mesh = sheet.commit()
		glimmer.material_override = _glimmer_material()
		glimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glimmer.visibility_range_end = 60.0
		add_child(glimmer)


static func _lay(sheet: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, kind: Color, fade: float = 0.0) -> void:
	sheet.set_normal(Vector3.UP)
	var points: Array[Vector3] = [a, b, c, a, c, d]
	for i: int in 6:
		# Blue: the light is lost towards the edge c-d.
		sheet.set_color(Color(kind.r, kind.g, fade if i in [2, 4, 5] else 0.0))
		sheet.add_vertex(points[i])


func _glimmer_material() -> ShaderMaterial:
	if _glimmer == null:
		_glimmer = ShaderMaterial.new()
		_glimmer.shader = preload("res://shaders/water_glimmer.gdshader")
		_glimmer.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	return _glimmer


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
			_sketch.set_gloom(0.0)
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


## Plain shapes and close ones alike know where the water is and what lies in the shade.
func _use(part: Array) -> void:
	super(part)
	for sketch: MeshSketch in part:
		if not sketch.is_marked():
			sketch.begin_house(_shape.water_line(), _rng.randf())


## To the right of the way at post i, so long that both bays meet at a bend.
func _across(i: int) -> Vector3:
	var here: Vector3 = _points[i]
	var before: Vector3 = here - _points[i - 1] if i > 0 else _points[1] - here
	var after: Vector3 = _points[i + 1] - here if i < _points.size() - 1 else before
	before = Vector3(before.x, 0, before.z).normalized()
	after = Vector3(after.x, 0, after.z).normalized()
	var way: Vector3 = (before + after).normalized()
	return way.cross(Vector3.UP) / maxf(way.dot(after), 0.5)


## A place beside post i, `out` metres to the right and `up` above the planks.
func _spot(i: int, out: float, up: float) -> Vector3:
	return _points[i] + _across(i) * out + Vector3.UP * up


## How far the ridge has sunk over post i.
func _sunk(i: int) -> float:
	var here: Vector3 = _points[i]
	return (0.0 if (i - 1) % pile_gap == 0 else sag) + wander * (0.5 + 0.5 * sin(here.x * 0.083 + here.z * 0.121)) + 0.05 * _luck(here)


## A number from 0 to 1 that belongs to a place.
static func _luck(at: Vector3) -> float:
	return absf(fmod(sin(at.x * 12.9898 + at.z * 78.233 + at.y * 3.1) * 437.585, 1.0))


## Shingles of many years: silver, brown, here and there green.
static func _shingles_at(at: Vector3) -> Color:
	var old: float = 0.5 + 0.5 * sin(at.x * 0.23 + at.z * 0.17)
	var tone: Color = SHINGLES[0].lerp(SHINGLES[1], old).lerp(SHINGLES[2], 0.5 * _luck(at * 1.7))
	tone = tone.lerp(SHINGLES[3], 0.4 * smoothstep(0.35, 1.0, sin(at.x * 0.11 - at.z * 0.14 + 1.0)))
	var light: float = 0.86 + 0.28 * _luck(at)
	return Color(tone.r * light, tone.g * light, tone.b * light, 0.5)


## Beam from one place to another; its height stands upright.
static func _beam(sketch: MeshSketch, from: Vector3, to: Vector3, thick: Vector2, color: Color, longer: float = 0.03) -> void:
	sketch.box((from + to) * 0.5, Vector3(thick.x, thick.y, from.distance_to(to) + longer), color, Basis.looking_at(to - from))


## Planks from edge to edge, pale and hollow where all people walk.
func _build_deck(a: Vector3, b: Vector3, turn: Basis) -> void:
	const COUNT: int = 7
	const SPOTS: Array[float] = [0.0, 0.26, 0.5, 0.74, 1.0]
	const LIGHT: Array[float] = [0.62, 1.05, 1.42, 1.05, 0.62]
	var half: float = width * 0.5
	var lefts: Array[Vector3] = [_spot(_bay, -half, 0.0), _spot(_bay + 1, -half, 0.0)]
	var rights: Array[Vector3] = [_spot(_bay, half, 0.0), _spot(_bay + 1, half, 0.0)]
	var up: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP]
	_sketch.set_gloom(0.30)
	_sketch.grain = turn.x
	for i: int in COUNT:
		var tone: Color = BuildingParts.shade(PLANKS, _rng, 0.22)
		var gap: float = 0.008 / COUNT
		var near: Vector2 = Vector2(i / float(COUNT) + gap, (i + 1) / float(COUNT) - gap)
		var step: float = _rng.randf_range(-0.012, 0.004)
		for k: int in SPOTS.size() - 1:
			var points: Array[Vector3] = []
			var colors: Array[Color] = []
			for corner: Vector2i in [Vector2i(k, 0), Vector2i(k, 1), Vector2i(k + 1, 1), Vector2i(k + 1, 0)]:
				var along: float = near[corner.y]
				var worn: float = 0.022 * smoothstep(0.0, 0.5, 0.5 - absf(SPOTS[corner.x] - 0.5))
				points.append(lefts[0].lerp(lefts[1], along).lerp(rights[0].lerp(rights[1], along), SPOTS[corner.x]) + Vector3.UP * (step - worn))
				var light: float = LIGHT[corner.x]
				colors.append(Color(tone.r * light, tone.g * light, tone.b * light, 0.0))
			_sketch.triangle(points[0], points[1], points[2], up, [colors[0], colors[1], colors[2]] as Array[Color])
			_sketch.triangle(points[0], points[2], points[3], up, [colors[0], colors[2], colors[3]] as Array[Color])
	_sketch.grain = Vector3.ZERO
	_sketch.set_gloom(0.9)
	_sketch.box((a + b) * 0.5 - Vector3.UP * 0.07, Vector3(width - 0.05, 0.05, a.distance_to(b)), HEAVY, turn)
	if not work.is_valid():
		_plain.set_gloom(0.30)
		_plain.box((a + b) * 0.5 - Vector3.UP * 0.06, Vector3(width, 0.09, a.distance_to(b)), PLANKS, turn)
	BuildingParts.add_box(_body, (a + b) * 0.5 - Vector3.UP * 0.16, Vector3(width + 0.2, 0.3, a.distance_to(b) + 0.25), turn)


func _faces_lake(at: Vector3, out: Vector3) -> bool:
	return lake != Vector2.INF and out.dot(Vector3(lake.x - at.x, 0, lake.y - at.z)) > 0.0


func _build_side(a: Vector3, _b: Vector3, turn: Basis, side: float) -> void:
	var i: int = _bay
	var out: Vector3 = turn.x * side
	var x: float = width * 0.5 * side
	var high: float = parapet_lake if _faces_lake(a, out) else parapet
	var upright := Basis(Vector3.UP, atan2(out.x, out.z))
	# The long beam below, upright boards nailed on from outside, a broad rail.
	_sketch.set_gloom(0.25)
	_beam(_sketch, _spot(i, x, -0.26), _spot(i + 1, x, -0.26), Vector2(0.30, 0.34), HEAVY)
	const BOARDS: int = 9
	var from: Vector3 = _spot(i, x, 0.0)
	var to: Vector3 = _spot(i + 1, x, 0.0)
	var broad: float = from.distance_to(to) / BOARDS
	for k: int in BOARDS:
		var at: Vector3 = from.lerp(to, (k + 0.5) / BOARDS)
		var low: float = _rng.randf_range(-0.50, -0.36)
		var top: float = high - _rng.randf_range(0.0, 0.03)
		# Now and then a board was replaced; the new one is still brown.
		var tone: Color = BuildingParts.shade(INSIDE * 0.9 if _rng.randf() < 0.03 else OLD_WOOD, _rng, 0.24)
		var crooked := upright * Basis(Vector3.BACK, _rng.randf_range(-0.008, 0.008))
		_sketch.set_gloom(0.04)
		_sketch.box(at + out * 0.08 + Vector3.UP * (top + low) * 0.5, Vector3(broad - _rng.randf_range(0.008, 0.022), top - low, 0.045), tone, crooked, MeshSketch.FRONT_AND_SIDES | 12)
		_sketch.set_gloom(0.42)
		_sketch.box(at + out * 0.055 + Vector3.UP * top * 0.5, Vector3(broad - 0.012, top, 0.01), BuildingParts.shade(INSIDE, _rng, 0.18), upright * Basis(Vector3.UP, PI), MeshSketch.FRONT_ONLY)
	_sketch.set_gloom(0.12)
	_beam(_sketch, _spot(i, x, high + 0.03), _spot(i + 1, x, high + 0.03), Vector2(0.24, 0.10), BuildingParts.shade(OLD_WOOD * 1.1, _rng, 0.1))
	_sketch.set_gloom(0.45)
	_beam(_sketch, _spot(i, x * 0.95, 0.44), _spot(i + 1, x * 0.95, 0.44), Vector2(0.10, 0.12), INSIDE * 0.8)
	# Under the eaves it is always dark.
	_sketch.set_gloom(0.15, 0.70, a.y + high, a.y + HEAD_ROOM)
	_sketch.box(_spot(i, x, HEAD_ROOM * 0.5), Vector3(0.20, HEAD_ROOM, 0.20), BuildingParts.shade(INSIDE * 0.72, _rng), upright)
	_sketch.set_gloom(0.72)
	_beam(_sketch, _spot(i, x, HEAD_ROOM), _spot(i + 1, x, HEAD_ROOM), Vector2(0.20, 0.22), HEAVY * 1.2)
	_sketch.box(a + out * width * 0.42 + Vector3.UP * (HEAD_ROOM - 0.24), Vector3(0.72, 0.12, 0.12), INSIDE * 0.7, turn * Basis(Vector3.BACK, side * -0.8))
	_build_roof(_sketch, i, side, true)
	var solid: Vector3 = (from + to) * 0.5 + Vector3.UP * high * 0.5
	BuildingParts.add_box(_body, solid, Vector3(0.2, high + 0.2, from.distance_to(to) + 0.1), Basis.looking_at(to - from))
	if not work.is_valid():
		_plain_side(i, x, side, high)


## The same colours and the same shade, in few large pieces.
func _plain_side(i: int, x: float, side: float, high: float) -> void:
	var middle: float = (high - 0.42) * 0.5
	_plain.set_gloom(0.06)
	_beam(_plain, _spot(i, x + side * 0.05, middle), _spot(i + 1, x + side * 0.05, middle), Vector2(0.10, high + 0.42), BuildingParts.shade(OLD_WOOD * 0.93, _rng, 0.06))
	_plain.set_gloom(0.12)
	_beam(_plain, _spot(i, x, high + 0.03), _spot(i + 1, x, high + 0.03), Vector2(0.24, 0.10), OLD_WOOD * 1.1)
	_plain.set_gloom(0.15, 0.70, _points[i].y + high, _points[i].y + HEAD_ROOM)
	_plain.box(_spot(i, x, HEAD_ROOM * 0.5), Vector3(0.20, HEAD_ROOM, 0.20), INSIDE * 0.72, Basis.looking_at(_across(i)))
	_plain.set_gloom(0.72)
	_beam(_plain, _spot(i, x, HEAD_ROOM), _spot(i + 1, x, HEAD_ROOM), Vector2(0.20, 0.22), HEAVY * 1.2)
	_build_roof(_plain, i, side, false)


## One side of the roof over one bay. Its corners belong to the posts, so it
## runs on without a step, also around the bends.
func _build_roof(sketch: MeshSketch, i: int, side: float, fine: bool) -> void:
	var out: float = width * 0.5 + eaves_out
	var low: float = ROOF_FOOT - eaves_out * STEEP
	var ridge: float = ROOF_FOOT + width * 0.5 * STEEP
	var corners: Array[Vector3] = [_spot(i, side * out, low - _sunk(i) * 0.6), _spot(i + 1, side * out, low - _sunk(i + 1) * 0.6), _spot(i + 1, 0.0, ridge - _sunk(i + 1)), _spot(i, 0.0, ridge - _sunk(i))]
	if side < 0.0:
		corners = [corners[1], corners[0], corners[3], corners[2]]
	# Seen from outside: low right, low left, ridge left, ridge right.
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var c: Vector3 = corners[2]
	var d: Vector3 = corners[3]
	var n: Vector3 = (d - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
	var ns: Array[Vector3] = [n, n, n]
	var tones: Array[Color] = [_shingles_at(a), _shingles_at(b), _shingles_at(c), _shingles_at(d)]
	sketch.set_gloom(0.0)
	_facing(sketch, a, b, c, ns, [tones[0], tones[1], tones[2]] as Array[Color])
	_facing(sketch, a, c, d, ns, [tones[0], tones[2], tones[3]] as Array[Color])
	# Boards below, and the thick dark edge of the shingles.
	var down: Vector3 = n * -0.13
	sketch.set_gloom(0.66)
	var under: Array[Vector3] = [-n, -n, -n]
	var boards: Color = INSIDE * 0.85
	boards.a = 0.0
	sketch.grain = (c - b).normalized()
	_facing(sketch, a + down, b + down, c + down, under, [boards, boards, boards] as Array[Color])
	_facing(sketch, a + down, c + down, d + down, under, [boards, boards, boards] as Array[Color])
	sketch.grain = Vector3.ZERO
	var front: Vector3 = Vector3(n.x, 0, n.z).normalized()
	var edges: Array[Vector3] = [front, front, front]
	sketch.set_gloom(0.35)
	_facing(sketch, a, b, b + down, edges, [HEAVY, HEAVY, HEAVY] as Array[Color])
	_facing(sketch, a, b + down, a + down, edges, [HEAVY, HEAVY, HEAVY] as Array[Color])
	if not fine:
		return
	# Ends of the shingles hang unevenly over the edge; rafters below them.
	var fall: Vector3 = (b - c).normalized()
	var lie := Basis((b - a).normalized(), n, (b - a).normalized().cross(n))
	const PIECES: int = 10
	sketch.set_gloom(0.0)
	for k: int in PIECES:
		var at: Vector3 = a.lerp(b, (k + 0.5) / PIECES)
		sketch.box(at + fall * _rng.randf_range(-0.12, 0.0) + n * _rng.randf_range(0.0, 0.025), Vector3(a.distance_to(b) / PIECES - 0.012, 0.035, 0.36), Color(BuildingParts.shade(_shingles_at(at) * 0.8, _rng, 0.2), 0.0), lie)
	sketch.set_gloom(0.62)
	for k: int in 3:
		var t: float = (k + 0.5) / 3.0
		var foot: Vector3 = a.lerp(b, t) + n * -0.19 - fall * 0.07
		_beam(sketch, foot, d.lerp(c, t) + n * -0.19, Vector2(0.11, 0.12), BuildingParts.shade(INSIDE * 0.75, _rng, 0.12))
	if side > 0.0:
		sketch.set_gloom(0.62)
		_beam(sketch, d - Vector3.UP * 0.22, c - Vector3.UP * 0.22, Vector2(0.17, 0.20), INSIDE * 0.7)
		# Two boards close the ridge.
		sketch.set_gloom(0.0)
		for other: float in [-1.0, 1.0]:
			var lean: Vector3 = turn_over(d - c, other)
			sketch.box((c + d) * 0.5 + lean * 0.10 + Vector3.UP * 0.02, Vector3(0.26, 0.035, c.distance_to(d) + _rng.randf_range(0.0, 0.10)), BuildingParts.shade(OLD_WOOD, _rng, 0.18), Basis(lean, lean.cross(d - c).normalized() * signf(lean.cross(d - c).y), (d - c).normalized()).orthonormalized())


## Down one side of a ridge that runs along `way`.
static func turn_over(way: Vector3, side: float) -> Vector3:
	return (way.cross(Vector3.UP).normalized() * side - Vector3.UP * STEEP).normalized()


## Triangle turned so that it shows to the side of its normals.
static func _facing(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3, normals: Array[Vector3], colors: Array[Color]) -> void:
	if (c - a).cross(b - a).dot(normals[0]) > 0.0:
		sketch.triangle(a, b, c, normals, colors)
	else:
		sketch.triangle(a, c, b, normals, [colors[0], colors[2], colors[1]] as Array[Color])


## Four leaning legs, joined in the length and across by crossed braces. No
## trestle is quite like its neighbour: people have mended them for a century.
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
	var tone: Color = BuildingParts.shade(HEAVY, _rng, 0.16)
	var legs: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var top := Vector3(at.x, high, at.z) + right * side * width * 0.47 + level * end * trestle * 0.44
			var foot := Vector3(at.x, bed - 0.6, at.z) + right * (side * (width * 0.47 + 0.75) + _rng.randf_range(-0.14, 0.14)) + level * (end * trestle * 0.58 + _rng.randf_range(-0.16, 0.16))
			_leg(foot, top, _rng.randf_range(0.19, 0.25), tone, water, high)
			legs.append_array([_on_leg(foot, top, water - 0.15), _on_leg(foot, top, high - 0.15)])
		_sketch.set_gloom(0.55)
		_sketch.box(Vector3(at.x, high + 0.02, at.z) + right * side * width * 0.47, Vector3(0.30, 0.26, trestle + _rng.randf_range(0.8, 1.2)), tone, turn)
	if _rng.randf() < 0.22:
		# A younger leg helps an old one.
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		var top := Vector3(at.x, high, at.z) + right * side * width * 0.50 + level * _rng.randf_range(-0.5, 0.5)
		_leg(Vector3(top.x, bed - 0.6, top.z) + right * side * 0.55, top, 0.17, INSIDE * 0.8, water, high)
	for end: float in [-1.0, 1.0]:
		_sketch.set_gloom(0.60)
		_sketch.box(Vector3(at.x, high - 0.20, at.z) + level * end * trestle * 0.44, Vector3(width + _rng.randf_range(0.8, 1.2), 0.26, 0.26), tone * 1.1, turn)
	# legs: left back low, high, left front low, high, right back ..., right front ...
	for pair: Array in [[0, 3], [2, 1], [4, 7], [6, 5], [0, 5], [4, 1], [2, 7], [6, 3]]:
		var low: Vector3 = legs[pair[0]].lerp(legs[pair[1]], _rng.randf_range(0.0, 0.08))
		_sketch.set_gloom(0.05, 0.70, water + 0.2, high)
		_sketch.stick(low, legs[pair[1]], 0.10, 0.10, 4, BuildingParts.shade(tone * 1.15, _rng))
		if not work.is_valid():
			_plain.set_gloom(0.05, 0.70, water + 0.2, high)
			_plain.stick(low, legs[pair[1]], 0.12, 0.12, 3, tone * 1.15)


## A leg: black with water weed at the bottom, in the shade at the top.
func _leg(foot: Vector3, top: Vector3, thick: float, tone: Color, water: float, high: float) -> void:
	var wet: Vector3 = _on_leg(foot, top, water + _rng.randf_range(0.28, 0.45))
	var damp: Vector3 = _on_leg(foot, top, water + 0.85)
	var color: Color = BuildingParts.shade(tone, _rng, 0.14)
	for sketch: MeshSketch in _both():
		var sides: int = 7 if sketch == _sketch else 4
		sketch.set_gloom(0.0)
		sketch.stick(foot, wet, thick * 1.08, thick * 1.02, sides, WET)
		sketch.stick(wet, damp, thick, thick * 0.97, sides, WET.lerp(color, 0.5))
		sketch.set_gloom(0.05, 0.75, water + 0.9, high)
		sketch.stick(damp, top, thick * 0.97, thick * 0.82, sides, color)


## The close shapes, and the plain ones where the bridge has them.
func _both() -> Array[MeshSketch]:
	var found: Array[MeshSketch] = [_sketch]
	if not work.is_valid():
		found.append(_plain)
	return found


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
	sketch.stick(Vector3.ZERO, Vector3(0, 0.86, 0), 0.17, 0.165, 7, WET)
	sketch.stick(Vector3(0, 0.86, 0), Vector3(0, 0.97, 0), 0.165, 0.15, 7, OLD_WOOD * 0.9)
	sketch.stick(Vector3(0, 0.97, 0), Vector3.UP, 0.15, 0.03, 7, OLD_WOOD * 1.2)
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
