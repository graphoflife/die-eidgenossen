class_name CoveredBridge
extends Node3D
## Wooden bridge on piles, with or without a roof, along a bent line.

const BAY: float = 2.6
const HEAD_ROOM: float = 2.75
const ON_LAND: float = 0.35           ## lower than this over the ground: only planks
const LOWEST: float = 0.95
const RISE: float = 9.0               ## length of the ramps

var line := PackedVector2Array()
var width: float = 3.2
var roofed: bool = true
## Gate towers over both ends.
var gate_houses: bool = false
## Which end gets one: the first, the last.
var gate_ends: Array[bool] = [true, true]
## Height of the walkway over the water in the middle.
var clearance: float = 2.7
## The land carries the bridge from so many metres behind the edge of the water.
var bank: float = 0.4
## Bays from one row of piles to the next.
var pile_gap: int = 2
## Gate towers: height of their walls and of the roof above, and its colour.
var gate_eaves: float = 6.9
var gate_rise: float = 3.6
var gate_roof: Color = TownParts.TILE
## Tie beams and king posts under the roof.
var tie_color: Color = TownParts.BEAM * 1.5
## Bays drawn as one mesh, so that what nobody sees can be left out.
var part_bays: int = 12
## From here on, in metres, a part is drawn from plain shapes, if there are any.
var plain_from: float = 75.0

var _shape: TerrainShape = TerrainShape.shared()
var _sketch := MeshSketch.new()
## The same bridge plainer: for the distance and for all shadows. May stay empty.
var _plain := MeshSketch.new()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
## The walkway from post to post, and the bay that is just being built.
var _points := PackedVector3Array()
var _bay: int = 0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = int(line[0].x) + 9
	add_child(_body)
	if roofed:
		add_to_group(&"roofs")
	if bank > 0.4:
		_reach_land()
	var points: PackedVector3Array = _walkway()
	_points = points
	var parts: Array[Array] = []
	for i: int in range(0, points.size(), part_bays):
		parts.append([MeshSketch.new(), MeshSketch.new()])
	for i: int in points.size() - 1:
		_use(parts[floori(float(i) / part_bays)])
		_bay = i
		_build_bay(points[i], points[i + 1], _is_on_land(points[i]) or _is_on_land(points[i + 1]))
	if gate_houses:
		for from_end: bool in [false, true]:
			if gate_ends[int(from_end)]:
				_sketch = MeshSketch.new()
				_build_gate_house(points, from_end)
				RoofSolid.add(_body, _sketch, Transform3D.IDENTITY, Transform3D.IDENTITY, true, _over_way)
				BuildingParts.add_mesh(self, _sketch)
	for i: int in range(1, points.size() - 1, pile_gap):
		_use(parts[floori(float(i) / part_bays)])
		_bay = i
		_build_piles(points[i], (points[i + 1] - points[i - 1]).normalized())
	for part: Array in parts:
		RoofSolid.add(_body, part[0] if part[1].is_empty() else part[1], Transform3D.IDENTITY, Transform3D.IDENTITY, false, _over_way)
		_add_part(part[0], part[1])


func _use(part: Array) -> void:
	_sketch = part[0]
	_plain = part[1]


func _add_part(sketch: MeshSketch, plain: MeshSketch) -> void:
	if sketch.is_empty():
		return
	var close: MeshInstance3D = BuildingParts.add_mesh(self, sketch)
	if plain.is_empty():
		return
	var far: MeshInstance3D = BuildingParts.add_mesh(self, plain)
	var shadow := far.duplicate() as MeshInstance3D
	far.visibility_range_begin = plain_from
	close.visibility_range_end = plain_from
	close.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.visibility_range_end = plain_from
	add_child(shadow)


## Whatever lies lower than this over the planks belongs to the way under the roof.
func _over_way(at: Vector3) -> float:
	const FREE: float = 1.9
	var nearest: Vector3 = _points[0]
	for point: Vector3 in _points:
		if Vector2(point.x - at.x, point.z - at.z).length_squared() < Vector2(nearest.x - at.x, nearest.z - at.z).length_squared():
			nearest = point
	return nearest.y + FREE


## For the rain, see rain.gd.
func roof_lines() -> Array[Array]:
	var found: Array[Array] = []
	var up := Vector3.UP * (_shape.water_line() + clearance + HEAD_ROOM)
	for i: int in line.size() - 1:
		found.append([Vector3(line[i].x, up.y, line[i].y), Vector3(line[i + 1].x, up.y, line[i + 1].y), width * 0.5 + 0.55])
	return found


## Lengthens both ends until they lie on the firm ground behind the quay.
func _reach_land() -> void:
	const FARTHEST: int = 12
	for end: int in 2:
		var tip: int = 0 if end == 0 else line.size() - 1
		var out: Vector2 = (line[tip] - line[1 if end == 0 else line.size() - 2]).normalized() * 0.5
		for i: int in FARTHEST:
			if _shape.lake_distance(line[tip].x, line[tip].y) > bank + 0.6:
				break
			line[tip] += out


## Rises from the ground at both ends to its full height.
func _walkway() -> PackedVector3Array:
	var flat := PackedVector2Array()
	for i: int in line.size() - 1:
		var bays: int = roundi(line[i].distance_to(line[i + 1]) / BAY)
		for k: int in bays:
			flat.append(line[i].lerp(line[i + 1], float(k) / bays))
	flat.append(line[line.size() - 1])
	var points := PackedVector3Array()
	# So many bays at each end lie on land; people walk across them.
	var dry: Array[int] = [0, 0]
	for end: int in 2:
		while _shape.lake_distance(flat[-1 - dry[end] if end == 1 else dry[end]].x, flat[-1 - dry[end] if end == 1 else dry[end]].y) > bank:
			dry[end] += 1
	for i: int in flat.size():
		var end: int = 0 if i * 2 < flat.size() else 1
		var from_end: int = mini(i, flat.size() - 1 - i)
		var ground: float = _shape.height_at(flat[i].x, flat[i].y)
		if from_end >= dry[end]:
			var last: Vector2 = flat[dry[0] - 1 if end == 0 else flat.size() - dry[1]] if dry[end] > 0 else flat[i]
			ground = _shape.height_at(last.x, last.y)
		var y: float = lerpf(ground + 0.05, _shape.water_line() + clearance, smoothstep(-0.5, RISE, (from_end - dry[end]) * BAY))
		# Never close to the water, where the shore is flat.
		points.append(Vector3(flat[i].x, maxf(y, _shape.water_line() + LOWEST), flat[i].y))
	return points


func _is_on_land(at: Vector3) -> bool:
	return at.y - _shape.height_at(at.x, at.z) < ON_LAND


func _build_bay(a: Vector3, b: Vector3, on_land: bool) -> void:
	var middle: Vector3 = (a + b) * 0.5
	var long: float = a.distance_to(b)
	var turn := Basis.looking_at(b - a)
	var right: Vector3 = turn.x
	var up := Vector3.UP
	_build_deck(a, b, turn)
	if on_land:
		# The lane along the river crosses here.
		for side: float in [-1.0, 1.0]:
			var ramp: Array = ramp_down(middle + right * side * (width * 0.5 + 0.1) - up * 0.01, right * side, long + 0.1, b - a)
			BuildingParts.add_box(_body, (ramp[0] as Transform3D).origin, ramp[1], (ramp[0] as Transform3D).basis)
		return
	for side: float in [-1.0, 1.0]:
		_build_side(a, b, turn, side)
	if roofed:
		_sketch.box(a + up * HEAD_ROOM, Vector3(width, 0.18, 0.16), tie_color, turn)
		_sketch.box(a + up * (HEAD_ROOM + width * 0.2), Vector3(0.12, width * 0.42, 0.12), tie_color, turn)


## The boards people walk on.
func _build_deck(a: Vector3, b: Vector3, turn: Basis) -> void:
	var middle: Vector3 = (a + b) * 0.5
	var long: float = a.distance_to(b)
	for i: int in 7:
		_sketch.box(middle + turn * Vector3(0, -0.06, ((i + 0.5) / 7.0 - 0.5) * long), Vector3(width, 0.09, long / 7.0 - 0.02), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.25), turn)
	BuildingParts.add_box(_body, middle - Vector3.UP * 0.16, Vector3(width + 0.2, 0.3, long + 0.25), turn)


## Wall, posts and roof on one side of a bay.
func _build_side(a: Vector3, b: Vector3, turn: Basis, side: float) -> void:
	var middle: Vector3 = (a + b) * 0.5
	var long: float = a.distance_to(b)
	var right: Vector3 = turn.x
	var up := Vector3.UP
	var edge: Vector3 = right * side * width * 0.5
	_sketch.box(middle + edge - up * 0.24, Vector3(0.26, 0.28, long + 0.1), TownParts.BEAM * 1.4, turn)
	if roofed:
		# The chapel bridge closes the town to the lake: more boards there.
		for board: int in 4 if gate_houses and edge.x > 0.0 else 3:
			_sketch.box(middle + edge + up * (0.24 + board * 0.33), Vector3(0.06, 0.31, long), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.2), turn)
	else:
		_sketch.box(middle + edge + up * 0.62, Vector3(0.09, 0.10, long), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), turn)
	_sketch.box(middle + edge + up * (1.43 if gate_houses and edge.x > 0.0 else 1.10), Vector3(0.20, 0.10, long + 0.05), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), turn)
	var high: float = HEAD_ROOM if roofed else 1.1
	_sketch.box(a + edge + up * high * 0.5, Vector3(0.17, high, 0.17), BuildingParts.shade(TownParts.BEAM * 1.5, _rng), Basis(up, atan2(-turn.z.x, -turn.z.z)))
	BuildingParts.add_box(_body, middle + edge + up * 0.6, Vector3(0.2, 1.3, long + 0.1), turn)
	if roofed:
		_sketch.box(middle + edge + up * HEAD_ROOM, Vector3(0.18, 0.2, long + 0.05), TownParts.BEAM * 1.4, turn)
		# Braces between post and beam.
		_sketch.box(a + edge * 0.86 + up * (HEAD_ROOM - 0.22), Vector3(0.62, 0.11, 0.11), TownParts.BEAM * 1.5, turn * Basis(Vector3.BACK, side * -0.8))
		var eaves: Vector3 = right * side * (width * 0.5 + 0.55) + up * (HEAD_ROOM - 0.12)
		var ridge: Vector3 = up * (HEAD_ROOM + width * 0.42)
		var tile: Color = BuildingParts.shade(TownParts.OLD_TILE, _rng, 0.10)
		TownParts.roof(_sketch, a + eaves, b + eaves, b + ridge, a + ridge, tile)


## Place and size of an invisible ramp from the edge of a deck down to the
## ground, so that nobody stumbles over the boards.
## `along` is the course of the deck, if it is not level.
static func ramp_down(edge: Vector3, out: Vector3, wide: float, along := Vector3.ZERO) -> Array:
	const LONG: float = 2.0
	const STEEP: float = 0.32
	var down: Vector3 = Vector3(out.x, 0, out.z).normalized() * cos(STEEP) - Vector3.UP * sin(STEEP)
	var turn := Basis.looking_at(down)
	if along != Vector3.ZERO:
		var up: Vector3 = along.cross(down).normalized()
		turn = Basis.looking_at(down, up * signf(up.y))
	return [Transform3D(turn, edge + down * LONG * 0.5 - turn.y * 0.1), Vector3(wide, 0.2, LONG)]


## Narrow tower of stone and timber where the bridge begins, open below.
func _build_gate_house(points: PackedVector3Array, from_end: bool) -> void:
	var first: int = 0
	while _is_on_land(points[-1 - first if from_end else first]) or _is_on_land(points[-2 - first if from_end else first + 1]):
		first += 1
	var a: Vector3 = points[-1 - first if from_end else first]
	var b: Vector3 = points[-3 - first if from_end else first + 2]
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var middle: Vector3 = (a + b) * 0.5
	var site := SiteSketch.new(Vector3.ZERO, _shape)
	site.base = _sketch
	site.near = _sketch
	site.rng = _rng
	# The front looks at the town.
	var place := Transform3D(Basis(Vector3.UP, atan2(-flat.x, -flat.z)), Vector3(middle.x, a.y, middle.z))
	var size := Vector2(width + 2.3, flat.length() + 0.6)
	var low: float = _shape.water_line() - 2.4 - a.y
	const OPEN: float = 3.35
	for side: float in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 + 0.68)
		site.block(place * Vector3(x, (low + OPEN) * 0.5, 0), Vector3(0.95, OPEN - low, size.y), TownParts.STONE, place.basis)
		BuildingParts.add_box(_body, place * Vector3(x, (low + OPEN) * 0.5, 0), Vector3(0.95, OPEN - low, size.y), place.basis)
		# Round arches at both ends.
		for i: int in 9:
			var angle: float = PI * (i + 0.5) / 9.0
			site.block(place * Vector3(cos(angle) * (width * 0.5 + 0.1), 2.35 + sin(angle) * 0.95, side * size.y * 0.5), Vector3(0.68, 0.42, 0.34), site.shade(TownParts.STONE * 1.2, 0.12), place.basis * Basis(Vector3.BACK, angle - PI * 0.5))
		for x2: float in [-1.0, 1.0]:
			site.block(place * Vector3(x2 * (width * 0.5 - 0.02), 3.05, side * (size.y * 0.5 - 0.05)), Vector3(0.75, 0.75, 0.28), TownParts.STONE, place.basis)
	site.block(place * Vector3(0, OPEN + 0.05, 0), Vector3(size.x + 0.5, 0.24, size.y + 0.5), TownParts.BEAM * 1.2, place.basis)
	FarmBuildings._walls(site, place, size + Vector2(0.35, 0.35), OPEN, gate_eaves, TownParts.WHITE)
	FarmBuildings.saddle(site, place, size + Vector2(0.35, 0.35), gate_eaves, gate_rise, 0.65, gate_rise * 0.55, gate_roof)
	for side: int in 4:
		var turn: Basis = place.basis.rotated(Vector3.UP, side * PI * 0.5)
		var wide: float = (size.x if side % 2 == 0 else size.y) + 0.35
		var out: float = ((size.y if side % 2 == 0 else size.x) + 0.35) * 0.5
		for y: float in [OPEN + 0.2, (OPEN + gate_eaves) * 0.5, gate_eaves - 0.1]:
			site.block(place.origin + turn * Vector3(0, y, out), Vector3(wide, 0.2, 0.13), TownParts.BEAM, turn)
		for i: int in 4:
			site.block(place.origin + turn * Vector3((i / 3.0 - 0.5) * (wide - 0.2), (OPEN + gate_eaves) * 0.5, out), Vector3(0.2, gate_eaves - OPEN, 0.13), TownParts.BEAM, turn)
		for side_x: float in [-1.0, 1.0]:
			site.block(place.origin + turn * Vector3(side_x * wide * 0.33, OPEN + (gate_eaves - OPEN) * 0.28, out), Vector3(0.16, (gate_eaves - OPEN) * 0.53, 0.11), TownParts.BEAM, turn * Basis(Vector3.BACK, side_x * 0.75))
		FarmBuildings._opening(site, place, place.basis.inverse() * (turn * Vector3(0, lerpf(OPEN, gate_eaves, 0.72), out)), Vector2(0.75, minf(0.95, (gate_eaves - OPEN) * 0.4)), side, false)


func _build_piles(at: Vector3, along: Vector3) -> void:
	var bed: float = _shape.height_at(at.x, at.z)
	if bed > at.y - 1.0:
		return
	var right: Vector3 = along.cross(Vector3.UP).normalized()
	for side: float in [-1.0, 0.0, 1.0]:
		var top: Vector3 = at + right * side * width * 0.46 - Vector3.UP * 0.4
		var foot := Vector3(at.x, bed - 0.6, at.z) + right * side * width * 0.72
		_sketch.stick(foot, top, 0.19, 0.16, 7, BuildingParts.shade(BuildingParts.OLD_LOG * 0.7, _rng))
	var turn := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	_sketch.box(at - Vector3.UP * 0.5, Vector3(width + 0.7, 0.28, 0.26), TownParts.BEAM * 1.4, turn)
	_sketch.box(Vector3(at.x, _shape.water_line() + 0.5, at.z), Vector3(width * 1.15, 0.14, 0.12), TownParts.BEAM * 1.4, turn * Basis(Vector3.BACK, 0.28))
