class_name TownRoof
extends RefCounted
## The roof of a town house: steep, with a flatter foot over the eaves and a
## ridge that sags with age. Gable or eaves to the street, half hips, stepped
## gables, dormers, a hoist and crooked chimneys.

const PARTS: int = 4
const THICK: float = 0.15

## Collects where snow can lie, see roof_snow.gd.
var snow: MeshSketch
var brush: HouseBrush      ## x across the ridge, z along it
var style: HouseStyle
var span: float
var long: float
## Overhang at the sides (-x, +x) and at the ends (-z, +z).
var over: Array[float] = [0.9, 0.9]
var ends: Array[float] = [0.4, 0.4]
var rise: float
var _sag: float
var _knee: float
var _knee_high: float


func _init(on: HouseBrush, with: HouseStyle, across: float, along: float) -> void:
	brush = on
	style = with
	span = across
	long = along
	rise = span * style.steepness
	_knee = span * 0.5 * 0.78
	_knee_high = rise * 0.20 + 0.14
	_sag = minf(long * 0.022, 0.24) * on.rng.randf_range(0.4, 1.2)


## Height of the roof at a distance from the ridge.
func height_at(x: float) -> float:
	x = absf(x)
	if x <= _knee:
		return lerpf(rise, _knee_high, x / _knee)
	return lerpf(_knee_high, -0.24, (x - _knee) / (span * 0.5 + 0.95 - _knee))


## hips = which ends (-z, +z) have their tip cut off by a small slope.
func draw(hips: Array[bool]) -> void:
	var hip_x: float = _knee * 0.42
	var inset: Array[float] = [0.0, 0.0]
	for i: int in 2:
		inset[i] = hip_x * 0.85 if hips[i] else 0.0
	brush.gloom(0.0, 0.0, 0.0, 1.0)
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		var outer: float = span * 0.5 + over[side]
		var rows: Array[Vector2] = [Vector2(outer, height_at(outer)), Vector2(_knee, _knee_high), Vector2(hip_x, height_at(hip_x)), Vector2(0.0, rise)]
		for row: int in 3:
			for part: int in PARTS:
				var a: Vector3 = _point(rows[row], way, float(part) / PARTS, inset, row)
				var b: Vector3 = _point(rows[row], way, float(part + 1) / PARTS, inset, row)
				var c: Vector3 = _point(rows[row + 1], way, float(part + 1) / PARTS, inset, row + 1)
				var d: Vector3 = _point(rows[row + 1], way, float(part) / PARTS, inset, row + 1)
				brush.face(brush.base, a, b, c, d, Vector3(way, 1.5, 0), style.tile)
				if snow != null:
					RoofSnow.patch(snow, brush.at * a, brush.at * b, brush.at * c, brush.at * d, row == 0, part == 0, part == PARTS - 1, true)
				if row == 0:
					# Shadowed underside and the edge above the gutterless eaves.
					var down := Vector3(0, -THICK, 0)
					brush.gloom(0.35, 0.8, height_at(outer), height_at(span * 0.5))
					brush.face(brush.base, a + down, b + down, c + down, d + down, Vector3(-way, -2, 0), style.beam * 1.4)
					brush.gloom(0.0, 0.0, 0.0, 1.0)
					brush.face(brush.base, a, b, b + down, a + down, Vector3(way, 0, 0), style.tile * Color(0.6, 0.6, 0.6, 1.0))
		_verges(rows, way, hips)
		_rafters(way, side)
		if over[side] > 0.4:  # otherwise a neighbour hides them
			_eave_tiles(rows[0], rows[1], way)
		_close_eaves(way)
	for i: int in 2:
		if hips[i]:
			var out: float = i * 2.0 - 1.0
			var y: float = height_at(hip_x)
			var foot: float = out * (long * 0.5 + ends[i] + 0.12)
			var tip := Vector3(0, rise, out * (long * 0.5 + ends[i] - inset[i]))
			var a := Vector3(-hip_x - 0.1, y - 0.12, foot)
			var b := Vector3(hip_x + 0.1, y - 0.12, foot)
			brush.face(brush.base, a, b, tip, tip, Vector3(0, 1, out), style.tile)
			brush.face(brush.base, a + Vector3.DOWN * 0.12, b + Vector3.DOWN * 0.12, Vector3(hip_x, y, out * long * 0.5), Vector3(-hip_x, y, out * long * 0.5), Vector3.DOWN, style.beam)
			brush.slab(Vector3(0, y - 0.16, foot - out * 0.02), Vector3(hip_x * 2.0 + 0.3, 0.12, 0.10), style.beam, Basis.IDENTITY if out > 0.0 else Basis(Vector3.UP, PI))
	_ridge_tiles(inset)


## Wall between the top floor and the slanting roof; without it one looks from
## the street into the empty attic.
func _close_eaves(way: float) -> void:
	var half: float = span * 0.5
	var top: float = height_at(half) - 0.03
	var x: float = way * (half - 0.025)
	var color: Color = style.boards if style.build == HouseStyle.Build.BOARDS else style.wall
	brush.gloom(0.6, 0.8, 0.0, top)
	for part: int in PARTS:
		var a: float = (float(part) / PARTS - 0.5) * long
		var b: float = (float(part + 1) / PARTS - 0.5) * long
		brush.face(brush.base, Vector3(x, -0.05, a), Vector3(x, -0.05, b), Vector3(x, top, b), Vector3(x, top, a), Vector3(way, 0, 0), color)
	brush.gloom(0.0, 0.0, 0.0, 1.0)


## The lowest row of tiles, each a little out of line and some slipped.
func _eave_tiles(low: Vector2, high: Vector2, way: float) -> void:
	const WIDE: float = 0.216
	var slope: Vector2 = (low - high).normalized()
	var out := Vector3(way * slope.x, slope.y, 0)
	var up := Vector3(-way * slope.y, slope.x, 0)
	var from: float = -long * 0.5 - ends[0]
	var count: int = int((long + ends[0] + ends[1]) / WIDE)
	for i: int in count:
		var t: float = (i + 0.5) / count
		var edge: Vector3 = _point(low, way, t, [0.0, 0.0], 0)
		edge.z = from + (i + 0.5) * (long + ends[0] + ends[1]) / count
		var slipped: float = 0.09 if brush.chance(0.05) else 0.0
		var tip: Vector3 = edge + out * (brush.rng.randf_range(0.015, 0.055) + slipped) + up * brush.rng.randf_range(0.010, 0.030)
		var back: Vector3 = edge - out * 0.26 + up * 0.012
		var side := Vector3(0, brush.rng.randf_range(-0.012, 0.012), WIDE * 0.48)
		var tone: Color = brush.shade(style.tile, 0.22)
		var down: Vector3 = up * -0.026
		brush.fine.eave_tile(brush.at * back, brush.at * edge, brush.at * tip, brush.at.basis * side, brush.at.basis * down, tone)


func _point(row: Vector2, way: float, t: float, inset: Array[float], number: int) -> Vector3:
	var cut: float = 1.0 if number == 3 else 0.0
	var z: float = lerpf(-long * 0.5 - ends[0] + inset[0] * cut, long * 0.5 + ends[1] - inset[1] * cut, t)
	return Vector3(way * row.x, row.y - _sag * number / 3.0 * 4.0 * t * (1.0 - t), z)


## Boards along the slanting edges of the gable, and the dark roof inside.
func _verges(rows: Array[Vector2], way: float, hips: Array[bool]) -> void:
	for i: int in 2:
		var out: float = i * 2.0 - 1.0
		var z: float = out * (long * 0.5 + ends[i])
		if ends[i] < 0.1:
			# Against a neighbour: only the cut edge of the roof.
			for row: int in 2 if hips[i] else 3:
				var a := Vector3(way * rows[row].x, rows[row].y, z)
				var b := Vector3(way * rows[row + 1].x, rows[row + 1].y, z)
				brush.face(brush.base, a, b, b + Vector3.DOWN * THICK, a + Vector3.DOWN * THICK, Vector3(0, 0, out), style.beam)
			continue
		for row: int in 2 if hips[i] else 3:
			var a := Vector3(way * rows[row].x, rows[row].y, z)
			var b := Vector3(way * rows[row + 1].x, rows[row + 1].y, z)
			var turn := Basis(Vector3.BACK, Vector2(b.x - a.x, b.y - a.y).angle())
			brush.block((a + b) * 0.5 + turn * Vector3(0, -0.10 * signf(turn.x.x), out * 0.018), Vector3(a.distance_to(b) + 0.06, 0.24, 0.07), style.beam, turn)
			var inner := Vector3(0, 0, -out * (ends[i] + 0.05))
			var down := Vector3(0, -0.14, 0)
			if row == 0:
				continue  # closed already
			brush.gloom(0.6, 0.6, 0.0, 1.0)
			brush.face(brush.base, a + down, b + down, b + down + inner, a + down + inner, Vector3(-way, -1.5, 0), style.beam)
			brush.gloom(0.0, 0.0, 0.0, 1.0)


func _rafters(way: float, side: int) -> void:
	if over[side] < 0.4:
		return
	var half: float = span * 0.5
	var outer: float = half + over[side] - 0.06
	var a := Vector2(half - 0.05, height_at(half - 0.05) - 0.22)
	var b := Vector2(outer, height_at(outer) - 0.22)
	var count: int = int(long / 0.85)
	brush.gloom(0.5, 0.5, 0.0, 1.0)
	for i: int in count:
		var z: float = ((i + 0.5) / count - 0.5) * long
		var turn := Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x) * way)
		brush.under(Vector3(way * (a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z), Vector3(a.distance_to(b), 0.13, 0.11), brush.shade(style.beam * 1.3), turn)
	brush.gloom(0.0, 0.0, 0.0, 1.0)


## Middle of the ridge, where a bird can sit; z runs along the ridge.
func ridge_seat() -> Transform3D:
	return brush.at * Transform3D(Basis.IDENTITY, Vector3(0, rise - _sag + 0.13, 0))


func _ridge_tiles(inset: Array[float]) -> void:
	var from: float = -long * 0.5 - ends[0] + inset[0]
	var to: float = long * 0.5 + ends[1] - inset[1]
	var count: int = maxi(int((to - from) / 0.42), 2)
	var color: Color = style.tile * Color(0.85, 0.85, 0.85, 1.0)
	# Their lower edges lie on the slopes.
	var steep: float = (rise - _knee_high) / _knee
	var low: float = -0.05 - steep * 0.19 + 0.02
	for i: int in count:
		var z0: float = lerpf(from, to, float(i) / count)
		var z1: float = lerpf(from, to, float(i + 1) / count) + 0.03
		var t: float = clampf((z0 + z1) * 0.5 / long + 0.5, 0.0, 1.0)
		var y: float = rise - _sag * 4.0 * t * (1.0 - t) + 0.05
		var tone: Color = brush.shade(color, 0.12)
		for way: float in [-1.0, 1.0]:
			brush.face(brush.fine, Vector3(0, y + 0.06, z0), Vector3(0, y + 0.03, z1), Vector3(way * 0.18, y + low + 0.02, z1), Vector3(way * 0.21, y + low, z0), Vector3(way, 1, 0), tone)
			brush.face(brush.fine, Vector3(0, y + 0.06, z0), Vector3(way * 0.21, y + low, z0), Vector3(0, y + low, z0), Vector3(0, y + low, z0), Vector3.FORWARD, tone)
			if i == count - 1:
				brush.face(brush.fine, Vector3(0, y + 0.03, z1), Vector3(way * 0.18, y + low + 0.02, z1), Vector3(0, y + low + 0.02, z1), Vector3(0, y + low + 0.02, z1), Vector3.BACK, tone)


## Wall under the end of the roof. out = -1 or 1 along the ridge.
func draw_gable(out: float, shown: bool, hipped: bool, proud: float) -> void:
	var z: float = long * 0.5
	var wall: HouseBrush = brush if out > 0.0 else brush.seen_from(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	var half: float = span * 0.5
	var color: Color = style.boards if style.build == HouseStyle.Build.BOARDS else style.wall
	if style.build == HouseStyle.Build.BOARDS:
		wall.base.grain = wall.at.basis.y
	var top_x: float = _knee * 0.42 if hipped else 0.0
	var rows: Array[Vector2] = [Vector2(half, 0.0), Vector2(half, height_at(half) - 0.04), Vector2(_knee, _knee_high - 0.04), Vector2(top_x, height_at(top_x) - 0.04)]
	wall.gloom(0.0, 0.62, _knee_high, rise)
	for i: int in 3:
		wall.face(wall.base, Vector3(-rows[i].x, rows[i].y, z), Vector3(rows[i].x, rows[i].y, z), Vector3(rows[i + 1].x, rows[i + 1].y, z), Vector3(-rows[i + 1].x, rows[i + 1].y, z), Vector3.BACK, color)
	wall.base.grain = Vector3.ZERO
	wall.gloom(0.0, 0.3, 0.0, rise)
	if style.stepped:
		_steps(wall, z)
	else:
		wall.slab(Vector3(0, 0.10, z + 0.03), Vector3(span + 0.08, 0.24, 0.18), style.beam)
	var floor_y: float = _knee_high + 0.1
	if style.build != HouseStyle.Build.STONE:
		_gable_frame(wall, z, floor_y)
	if not shown:
		wall.pane(Vector3(0, floor_y + 0.7, z + 0.02), Vector2(0.5, 0.7))
		return
	var hoisting: bool = style.hoist and span < 8.0
	_gable_opening(wall, Vector2(0, floor_y + 0.22), z, hoisting)
	if rise > 5.0 and height_at(0.6) > floor_y + 2.6:
		_gable_opening(wall, Vector2(0, floor_y + 2.0), z, false)
	if hoisting:
		_hoist(wall, minf(floor_y + 2.0, height_at(0.15) - 0.35), z, proud)


## Beams that follow the outline of the gable.
func _gable_frame(wall: HouseBrush, z: float, floor_y: float) -> void:
	for y: float in [floor_y, floor_y + 1.62]:
		var reach: float = _knee * (rise - y) / (rise - _knee_high) - 0.1
		if reach > 0.5:
			wall.slab(Vector3(0, y, z + 0.02), Vector3(reach * 2.0, 0.19, 0.14), style.beam)
	for x: float in [-0.66, 0.66, -span * 0.32, span * 0.32]:
		var top: float = height_at(x) - 0.25
		if top - 0.2 > 0.6:
			wall.slab(Vector3(x, (top + 0.2) * 0.5, z), Vector3(0.17, top - 0.2, 0.13), style.beam)
	for side: float in [-1.0, 1.0]:
		if style.braces == HouseStyle.Braces.BENT:
			wall.bent(Vector2(side * span * 0.32, floor_y), Vector2(side * 0.7, minf(floor_y + 1.5, height_at(0.7) - 0.3)), -side * 0.16, z + 0.05, 0.15, style.beam)
		else:
			wall.strut(Vector2(side * span * 0.30, floor_y), Vector2(side * 0.72, minf(floor_y + 1.3, height_at(0.7) - 0.3)), z - 0.008, 0.14, 0.11, style.beam)


func _gable_opening(wall: HouseBrush, foot: Vector2, z: float, door: bool) -> void:
	var size := Vector2(0.92, 1.35) if door else Vector2(0.62, 0.88)
	var middle := Vector3(foot.x, foot.y + size.y * 0.5, z)
	var frame: Color = style.stone * Color(1.25, 1.25, 1.25, 1.0) if style.build == HouseStyle.Build.STONE else style.beam
	if door:
		for i: int in 4:
			wall.slab(middle + Vector3((i - 1.5) * 0.23, 0, 0.0), Vector3(0.22, size.y, 0.08), wall.shade(style.boards * 0.9, 0.15))
	else:
		wall.pane(middle + Vector3(0, 0, 0.02), size)
		wall.trim(middle + Vector3(0, 0, 0.03), Vector3(0.05, size.y, 0.05), style.beam)
	for side: float in [-1.0, 1.0]:
		wall.slab(middle + Vector3(side * (size.x * 0.5 + 0.05), 0, 0.04), Vector3(0.13, size.y + 0.2, 0.20), frame)
		wall.slab(middle + Vector3(0, side * (size.y * 0.5 + 0.05), 0.05), Vector3(size.x + 0.3, 0.12, 0.24), frame)


## Beam with a wheel and a rope to pull goods up under the roof.
func _hoist(wall: HouseBrush, y: float, z: float, proud: float) -> void:
	var reach: float = maxf(proud, 0.5) + 0.75
	wall.gloom(0.0, 0.0, 0.0, 1.0)
	wall.slab(Vector3(0, y, z + reach * 0.5), Vector3(0.18, 0.22, reach), style.beam)
	wall.bracket(Vector3(0, y - 0.1, z), reach * 0.7, 0.55, 0.12, style.beam)
	var hook := Vector3(0, y - 0.22, z + reach - 0.18)
	wall.near.cut_log(wall.at * (hook - Vector3(0.05, 0, 0)), wall.at * (hook + Vector3(0.05, 0, 0)), 0.14, BuildingParts.DARK, BuildingParts.PLANK, 8)
	var low: float = y - wall.rng.randf_range(1.6, 4.2)
	wall.stick(hook + Vector3(0, 0, 0.13), Vector3(0, low, hook.z + 0.13), 0.018, Color(0.34, 0.25, 0.13, 0.0), 4)
	var goods: Transform3D = wall.at * Transform3D(Basis.IDENTITY, Vector3(0, low - 0.62, hook.z + 0.13))
	if wall.chance(0.5):
		StreetProps.barrel(wall.near, goods.translated_local(Vector3(0, 0.0, 0)), wall.rng, 0.62)
	else:
		for ring: Vector4 in [Vector4(0.0, 0.17, 0.2, 0.24), Vector4(0.2, 0.24, 0.45, 0.16), Vector4(0.45, 0.16, 0.6, 0.03)]:
			wall.near.stick(goods.origin + Vector3.UP * ring.x, goods.origin + Vector3.UP * ring.z, ring.y, ring.w, 8, StreetProps.SACK)


## Gable wall that climbs over the roof like a staircase.
func _steps(wall: HouseBrush, z: float) -> void:
	const COUNT: int = 6
	var half: float = span * 0.5
	var high: float = rise + 0.55
	for i: int in COUNT:
		var y0: float = high * i / COUNT
		var y1: float = high * (i + 1) / COUNT
		# Wide enough to hide the roof at the foot of the step.
		var reach: float = minf(_reach_at(y0) + 0.22, half) if i > 0 else half
		if i == COUNT - 1:
			reach = 0.42
		wall.block(Vector3(0, (y0 + y1) * 0.5, z + 0.06), Vector3(reach * 2.0, y1 - y0 + 0.01, 0.42), style.wall)
		for side: float in [-1.0, 1.0]:
			var next: float = 0.0 if i == COUNT - 1 else (minf(_reach_at(y1) + 0.22, half) if i < COUNT - 2 else 0.42)
			var wide: float = maxf(reach - next, 0.4) + 0.1
			wall.block(Vector3(side * (reach + 0.05 - wide * 0.5), y1 + 0.05, z + 0.06), Vector3(wide, 0.12, 0.56), style.stone * Color(1.2, 1.2, 1.2, 1.0))


func _reach_at(y: float) -> float:
	return _knee * (rise - y) / (rise - _knee_high) if y > _knee_high else span * 0.5


## Dormers on one slope. side: 0 = -x, 1 = +x.
func draw_dormers(side: int, count: int) -> void:
	var way: float = side * 2.0 - 1.0
	for i: int in count:
		var z: float = ((i + 0.5) / count - 0.5) * long * 0.82
		var goods: bool = count == 1 and style.hoist
		var wide: float = 1.5 if goods else brush.rng.randf_range(0.95, 1.2)
		var tall: float = 1.35 if goods else 0.85
		var foot: float = _knee_high + 0.05
		var x: float = _reach_at(foot) - 0.05
		var out: HouseBrush = brush.seen_from(Transform3D(Basis(Vector3.UP, way * PI * 0.5), Vector3(0, foot, z)))
		var color: Color = style.boards if style.build == HouseStyle.Build.BOARDS else style.wall
		var tip: float = tall + wide * 0.5
		var back: float = maxf(_reach_at(foot + tip), 0.0)
		out.gloom(0.0, 0.4, 0.2, tall)
		out.sheet(-wide * 0.5, -0.3, wide * 0.5, tall, x, color)
		out.face(out.base, Vector3(-wide * 0.5, tall, x), Vector3(wide * 0.5, tall, x), Vector3(0, tip - 0.06, x), Vector3(0, tip - 0.06, x), Vector3.BACK, color)
		for s: float in [-1.0, 1.0]:
			out.face(out.base, Vector3(s * wide * 0.5, -0.3, x), Vector3(s * wide * 0.5, tall, x), Vector3(s * wide * 0.5, tall, _reach_at(foot + tall)), Vector3(s * wide * 0.5, 0, _reach_at(foot)), Vector3(s, 0, 0), style.boards)
			out.slab(Vector3(s * (wide * 0.5 - 0.06), tall * 0.5, x + 0.02), Vector3(0.14, tall, 0.12), style.beam)
			var eave := Vector3(s * (wide * 0.5 + 0.22), tall - 0.17, x + 0.32)
			var ridge := Vector3(0, tip, x + 0.32)
			var low_back := Vector3(eave.x, eave.y, _reach_at(foot + eave.y))
			var high_back := Vector3(0, tip, back)
			out.face(out.base, eave, ridge, high_back, low_back, Vector3(s, 1.5, 0), style.tile)
			var down := Vector3(0, -0.08, 0)
			out.face(out.base, eave + down, ridge + down, high_back + down, low_back + down, Vector3(-s, -1.5, 0), style.beam)
			out.face(out.base, eave, low_back, low_back + down, eave + down, Vector3(s, 0, 0), style.tile * Color(0.6, 0.6, 0.6, 1.0))
			out.strut(Vector2(eave.x, eave.y - 0.04), Vector2(0, tip - 0.04), x + 0.31, 0.13, 0.06, style.beam)
		out.slab(Vector3(0, 0.02, x + 0.05), Vector3(wide + 0.1, 0.12, 0.2), style.beam)
		out.slab(Vector3(0, tall - 0.04, x + 0.02), Vector3(wide, 0.12, 0.12), style.beam)
		if goods:
			for k: int in 4:
				out.slab(Vector3((k - 1.5) * 0.27, tall * 0.5, x + 0.01), Vector3(0.26, tall - 0.16, 0.06), out.shade(style.shutter, 0.1))
			_hoist(out, tip - 0.30, x, 0.32)
		else:
			out.pane(Vector3(0, tall * 0.5, x + 0.02), Vector2(wide - 0.3, tall - 0.18))
			out.trim(Vector3(0, tall * 0.5, x + 0.03), Vector3(0.06, tall - 0.16, 0.06), style.beam)


## Returns the mouth of the first chimney.
func draw_chimneys(count: int) -> Vector3:
	var mouth := Vector3.ZERO
	for i: int in count:
		var x: float = brush.rng.randf_range(0.10, 0.45) * _knee * (1.0 if brush.chance(0.5) else -1.0)
		var z: float = (brush.rng.randf_range(-0.34, 0.34) if count == 1 else (i - 0.5) * 0.6) * long
		var foot: float = height_at(x) - 0.6
		var top: float = rise + brush.rng.randf_range(0.7, 1.4)
		var turn := Basis.from_euler(Vector3(brush.rng.randf_range(-0.05, 0.05), brush.rng.randf_range(-0.2, 0.2), brush.rng.randf_range(-0.05, 0.05)))
		var wide: float = brush.rng.randf_range(0.62, 0.85)
		var stone: Color = brush.shade(style.stone * Color(1.05, 0.95, 0.85, 1.0) if brush.chance(0.6) else HouseStyle.PLASTERS[0] * Color(0.85, 0.85, 0.85, 1.0), 0.1)
		brush.block(Vector3(x, (foot + top) * 0.5, z), Vector3(wide, top - foot, wide * 1.1), stone, turn)
		brush.block(Vector3(x, top - 0.02, z), Vector3(wide + 0.18, 0.14, wide * 1.1 + 0.18), stone * Color(0.8, 0.8, 0.8, 1.0), turn)
		for side: float in [-1.0, 1.0]:
			brush.thing(Vector3(x + side * wide * 0.36, top + 0.18, z), Vector3(0.12, 0.30, wide), stone, turn)
			brush.block(Vector3(x + side * wide * 0.27, top + 0.44, z), Vector3(wide * 0.68, 0.06, wide * 1.2), style.tile, turn * Basis(Vector3.BACK, -side * 0.5))
		if i == 0:
			mouth = brush.at * Vector3(x, top + 0.4, z)
	return mouth
