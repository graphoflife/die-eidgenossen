class_name KitFoot
extends RefCounted
## The foot of anything that stands on its own: finds the level of the floor
## from the land below the whole outline, never from one point. Below it comes
## masonry down into the ground, and steps to the door. Coordinates of the house: x to
## the right, z to the front, y = 0 is the floor.

const DEEPER: float = 0.4             ## metres of masonry in the ground
const PROUD: float = 0.09             ## how far the foot stands out of the wall
const CUT_IN: float = 1.15            ## so high may the land stand behind the house
const DRY: float = 0.7                ## the floor lies so far above water
const STEP: float = 0.185
const TREAD: float = 0.29
const STAIR: float = 1.25             ## width of the stairs
const CELLAR: float = 2.05            ## from this height on the foot has a door of its own
const APART: float = 1.0              ## metres between two questions to the land

var size: Vector2
var place: Transform3D
## Height of the land over the floor along each side: front, back, left, right, seen
## from outside from left to right.
var lows: Array[PackedFloat32Array] = []
var lowest: float
var water: float = -INF
## Volumes: middle, size, turn, and the corners of ramps.
var boxes: Array[Array] = []
var ramps: Array[PackedVector3Array] = []

## Way from the door down to the land, in the house: where one walks.
var way_down := PackedVector3Array()

var _land: Callable


## at, facing as in LucernePlan (0 = the front looks to +z). water_at may be empty.
## Front windows one should be able to look through from the landing before the door.
var window_beside: Array[WallHole] = []
## An open gate beside the door: one landing serves both.
var gate: WallHole

func _init(at: Vector2, facing: float, outline: Vector2, land: Callable, water_at := Callable(), has_room: bool = false) -> void:
	size = outline
	_land = land
	var turn := Basis(Vector3.UP, facing)
	place = Transform3D(turn, Vector3(at.x, 0.0, at.y))
	var heights: Array[PackedFloat32Array] = []
	var highest: Array[float] = []
	lowest = INF
	for side: int in 4:
		var row := PackedFloat32Array()
		var count: int = maxi(ceili(_wide(side) / APART), 2)
		for i: int in count + 1:
			row.append(land_at(_on_side(side, (float(i) / count - 0.5) * _wide(side), 0.35)))
		heights.append(row)
		var top: float = -INF
		for high: float in row:
			top = maxf(top, high)
			lowest = minf(lowest, high)
		highest.append(top)
	var level: float = maxf(highest[0] + 0.14, maxf(highest[1], maxf(highest[2], highest[3])) - CUT_IN)
	if has_room:
		# The land must not come through the floor.
		for i: int in 49:
			level = maxf(level, land_at(Vector3((i % 7 - 3) / 6.0 * size.x, 0, (floorf(i / 7.0) - 3) / 6.0 * size.y)) + 0.14)
	if water_at.is_valid():
		var wet: float = water_at.call(at)
		level = maxf(level, wet + DRY)
		if lowest < wet:
			water = wet - level
	place.origin.y = level
	lowest -= level
	for row: PackedFloat32Array in heights:
		for i: int in row.size():
			row[i] -= level
		lows.append(row)


func _wide(side: int) -> float:
	return size.x if side < 2 else size.y


static func turn_of(side: int) -> Basis:
	return Basis(Vector3.UP, [0.0, PI, -PI * 0.5, PI * 0.5][side])


func _on_side(side: int, x: float, out: float) -> Vector3:
	return turn_of(side) * Vector3(x, 0, (size.y if side < 2 else size.x) * 0.5 + out)


## Height of the land at a place of the house, in the world.
func land_at(spot: Vector3) -> float:
	var world: Vector3 = place * spot
	return _land.call(Vector2(world.x, world.z))


## The same over the floor.
func ground_at(spot: Vector3) -> float:
	return land_at(spot) - place.origin.y


## Land at the left and right end of a side, for what is drawn along the wall.
func ends_of(side: int) -> Vector2:
	return Vector2(lows[side][0], lows[side][-1])


func draw(brush: HouseBrush, stone: Color) -> void:
	var lime: Color = stone * Color(0.72, 0.70, 0.66, 1.0)
	for side: int in 4:
		var wall: HouseBrush = brush.seen_from(Transform3D(turn_of(side), _on_side(side, 0.0, 0.0)))
		var row: PackedFloat32Array = lows[side]
		var wide: float = _wide(side) + PROUD * 2.0
		var parts: int = row.size() - 1
		# Every stretch reaches down to its own ground; the top is level.
		for i: int in parts:
			var a: float = (float(i) / parts - 0.5) * wide
			var b: float = (float(i + 1) / parts - 0.5) * wide
			var low: float = minf(row[i], row[i + 1]) - DEEPER
			if low > -0.05:
				continue
			wall.face(wall.base, Vector3(a, low, PROUD), Vector3(b, low, PROUD), Vector3(b, 0.0, PROUD), Vector3(a, 0.0, PROUD), Vector3.BACK, lime)
		var courses := Transform3D(wall.at.basis, wall.at * Vector3(-wide * 0.5, 0, PROUD))
		StoneWork.courses(wall.fine, courses, wide, Vector2(row[0], row[-1]) - Vector2.ONE * 0.15, Vector2.ZERO, brush.rng, stone, 0.27, 0.05)
		# A ledge of flat stones closes the foot against the wall.
		wall.block(Vector3(0, 0.03, PROUD * 0.5), Vector3(wide + 0.06, 0.11, 0.22), stone * Color(1.12, 1.10, 1.05, 1.0))
	var bottom: float = lowest - DEEPER
	boxes.append([Vector3(0, bottom * 0.5, 0), Vector3(size.x + PROUD * 2.0, -bottom, size.y + PROUD * 2.0), Basis.IDENTITY])


## Steps to a door in the front. Few steps go straight out, more run along the wall
## to where the land is higher. Returns the side the stairs take, for the cellar door.
func draw_stairs(brush: HouseBrush, door: float, stone: Color, wood: Color) -> float:
	var front: float = size.y * 0.5 + PROUD
	way_down = [Vector3(door, 0, front + 0.4)]
	var drop: float = -ground_at(Vector3(door, 0, front + 0.7))
	if gate != null:
		drop = maxf(drop, -ground_at(Vector3(gate.x, 0, front + 0.7)))
	if drop < 0.10:
		return 0.0
	var count: int = maxi(ceili(drop / STEP), 1)
	if count <= 5 and gate == null:
		drop = -ground_at(Vector3(door, 0, front + 0.35 + count * TREAD))
		count = clampi(ceili(drop / STEP), 1, 7)
		for i: int in count:
			var high: float = -i * drop / count - 0.02
			var out: float = front + 0.45 + i * TREAD
			var low: float = minf(ground_at(Vector3(door, 0, out)), high - 0.1) - 0.25
			brush.block(Vector3(door, (high + low) * 0.5, front + (out - front) * 0.5 + 0.0), Vector3(STAIR + 0.35 + i * 0.05, high - low, out - front), brush.shade(stone * 1.12, 0.10))
		_ramp(Vector3(door, 0, front), Vector3(0, 0, 1), STAIR + 0.35, 0.45, count * TREAD + 0.3, drop + 0.02)
		return 0.0
	return _side_stairs(brush, door, front, stone, wood)


func _side_stairs(brush: HouseBrush, door: float, front: float, stone: Color, wood: Color) -> float:
	const SHORT: float = 0.85
	var left: float = ground_at(Vector3(-size.x * 0.5, 0, front + 0.6))
	var right: float = ground_at(Vector3(size.x * 0.5, 0, front + 0.6))
	var way: float = 1.0 if (right > left + 0.25) or (absf(right - left) <= 0.25 and door < 0.0) else -1.0
	if gate != null:
		way = signf(gate.x - door)
	# The landing reaches past the nearest window it should serve.
	var far: float = SHORT
	for hole: WallHole in window_beside:
		if (hole.x - door) * way > 0.0 and (far == SHORT or absf(hole.x - door) + hole.w * 0.5 + 0.25 < far):
			far = absf(hole.x - door) + hole.w * 0.5 + 0.25
	var middle: float = door + way * (far - SHORT) * 0.5
	var out: float = front + STAIR * 0.5
	# Walk along until the steps meet the land.
	var count: int = 0
	while count < 40:
		count += 1
		if -count * STEP < ground_at(Vector3(door + way * (far + count * TREAD), 0, out)) + 0.06:
			break
	var landing_low: float = minf(ground_at(Vector3(door, 0, out)), ground_at(Vector3(door + way * far, 0, out))) - 0.4
	brush.block(Vector3(middle, landing_low * 0.5 - 0.02, out), Vector3(SHORT + far, -landing_low, STAIR), stone * Color(0.72, 0.70, 0.66, 1.0))
	brush.block(Vector3(middle, -0.05, out + 0.03), Vector3(SHORT + far + 0.10, 0.10, STAIR + 0.06), stone * Color(1.15, 1.12, 1.06, 1.0))
	_stones(brush, middle - (SHORT + far) * 0.5, SHORT + far, Vector2(-0.12, -0.12), front + STAIR, stone)
	boxes.append([Vector3(middle, landing_low * 0.5 - 0.02, out), Vector3(SHORT + far, -landing_low, STAIR), Basis.IDENTITY])
	var last: Vector3 = Vector3(door, 0, out)
	for i: int in range(1, count):
		var x: float = door + way * (far + (i - 0.5) * TREAD)
		var top: float = -i * STEP
		var low: float = minf(ground_at(Vector3(x, 0, out)), top - 0.1) - 0.3
		brush.block(Vector3(x, (top + low) * 0.5, out), Vector3(TREAD + 0.03, top - low, STAIR), stone * Color(0.72, 0.70, 0.66, 1.0))
		brush.block(Vector3(x + way * 0.02, top - 0.035, out + 0.03), Vector3(TREAD + 0.07, 0.09, STAIR + 0.06), brush.shade(stone * Color(1.15, 1.12, 1.06, 1.0), 0.08))
		last = Vector3(x, top, out)
	way_down = [Vector3(door, 0, out), Vector3(door + way * (far + count * TREAD + 0.8), -count * STEP, out)]
	_ramp(Vector3(door + way * far, 0, out - STAIR * 0.5), Vector3(way, 0, 0), STAIR, 0.0, count * TREAD, count * STEP)
	var long: float = (count - 1) * TREAD
	var tops := Vector2(-STEP - 0.10, -(count - 1) * STEP - 0.10)
	if long > 0.3:
		_stones(brush, door + far if way > 0.0 else door - far - long, long, tops if way > 0.0 else Vector2(tops.y, tops.x), front + STAIR, stone)
	# A plain rail on the open side.
	var edge: float = front + STAIR - 0.07
	var high := Vector3.UP * 0.95
	var from := Vector3(door - way * SHORT, 0, edge)
	var corner := Vector3(door + way * far, 0, edge)
	var foot := Vector3(last.x, last.y, edge)
	brush.slab_faces = MeshSketch.ALL_FACES
	for post: Vector3 in [from, corner, corner.lerp(foot, 0.5), foot]:
		brush.block(post + high * 0.48, Vector3(0.11, 1.05, 0.11), brush.shade(wood))
	for pair: Array in [[from, corner], [corner, foot]]:
		var along: Vector3 = pair[1] - pair[0]
		var turn := Basis(Vector3.BACK, atan2(along.y, along.x))
		for share: float in [1.0, 0.52]:
			brush.block((pair[0] as Vector3 + pair[1]) * 0.5 + high * share, Vector3(along.length() + 0.12, 0.09, 0.08), brush.shade(wood), turn)
	brush.block(from + high + Vector3(0, 0, -STAIR * 0.5), Vector3(0.08, 0.09, STAIR), brush.shade(wood))
	brush.solid(Vector3((from.x + corner.x) * 0.5, 0.52, edge), Vector3(absf(corner.x - from.x), 1.04, 0.10))
	brush.solid(from + Vector3(0, 0.52, -STAIR * 0.5), Vector3(0.10, 1.04, STAIR))
	var slope: Vector3 = foot - corner
	if slope.length() > 0.1:
		brush.solid(Vector3.ZERO, Vector3(slope.length(), 0.98, 0.10), Transform3D(Basis(Vector3.BACK, atan2(slope.y, slope.x)), (corner + foot) * 0.5 + Vector3.UP * 0.52))
	return way


## Masonry in the open side of the stairs, down to the land.
func _stones(brush: HouseBrush, x: float, wide: float, tops: Vector2, z: float, stone: Color) -> void:
	var lows_here := Vector2(ground_at(Vector3(x, 0, z)), ground_at(Vector3(x + wide, 0, z))) - Vector2.ONE * 0.15
	StoneWork.courses(brush.fine, brush.at * Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), wide, lows_here, tops, brush.rng, stone, 0.25, 0.04)


## Smooth slope over the steps. from = its upper edge, `flat` metres level first.
func _ramp(from: Vector3, way: Vector3, wide: float, flat: float, long: float, drop: float) -> void:
	var side: Vector3 = Vector3(0, 0, 1) if absf(way.x) > 0.5 else Vector3(1, 0, 0)
	var middle: Vector3 = Vector3.ZERO if absf(way.x) > 0.5 else -side * wide * 0.5
	var corners := PackedVector3Array()
	for across: float in [0.0, wide]:
		var a: Vector3 = from + middle + side * across
		corners.append_array([a, a + way * flat, a + way * (flat + long) + Vector3.DOWN * drop, a + Vector3.DOWN * (drop + 0.3), a + way * (flat + long) + Vector3.DOWN * (drop + 0.3)])
	ramps.append(corners)


## Door into the vaulted cellar, where the foot is high enough.
func draw_cellar(brush: HouseBrush, x: float, stone: Color, wood: Color) -> void:
	var front: float = size.y * 0.5 + PROUD
	var low: float = maxf(ground_at(Vector3(x - 0.7, 0, front + 0.4)), ground_at(Vector3(x + 0.7, 0, front + 0.4)))
	if -low < CELLAR:
		return
	var hole: WallHole = WallHole.make(x, low + 0.05, 1.35, minf(-low - 0.35, 2.0), 0.6)
	var boards: int = 5
	for i: int in boards:
		brush.slab(Vector3(x + ((i + 0.5) / boards - 0.5) * hole.w, hole.y + hole.h * 0.42, front + 0.02), Vector3(hole.w / boards - 0.012, hole.h * 0.84, 0.05), brush.shade(wood, 0.14))
	brush.stone_frame(hole, front + 0.03, stone * Color(1.2, 1.18, 1.12, 1.0), 0.26)
