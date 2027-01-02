class_name CourseFittings
extends RefCounted
## Finds by itself where gates and safety nets of a SkiCourse stand: gates in
## even steps, nets outside of bends and above steep drops. No numbers by hand,
## so a new course needs only its line.

## From one gate to the next, metres; none where one flies or cannot fit through.
const GATES_APART: float = 95.0
const GATE_OPEN: float = 4.6
const LEAST_OPEN: float = 3.0
## Before an edge none for so far, after it none for so far.
const EDGE_CLEAR := Vector2(12.0, 80.0)
## Gates stand so far to the inside of a bend, share of the free width.
const TO_THE_INSIDE: float = 0.55
## Bends sharper than this radius have a net outside, metres.
const SHARP: float = 170.0
## The net begins so far before a bend and ends so far after it.
const NET_BEFORE: float = 20.0
const NET_AFTER: float = 45.0
## So far outside of the groomed snow it stands.
const NET_OUT: float = 5.0
## Behind an edge one lands beside the bend: there the net swings out by so much more.
const LANDING_OUT: float = 14.0
## It does so from this far before the edge to this far after it.
const LANDING := Vector2(5.0, 95.0)
## Over which length it swings, metres.
const SWINGS: float = 25.0
## Where the ground so far beside the net lies so much lower, there is one too.
const DROP_ASIDE: float = 12.0
const DROP: float = 8.0
const STEP: float = 5.0
## Both sides of the finish have a net, from so far before the line to so far after it, metres.
const FINISH_NET := Vector2(45.0, 45.0)
## A last net stands across the way, so far behind the end of the groomed snow, metres: behind it
## are houses. Between it and those at the sides one walks out.
const END_NET: float = 3.0
## Spectators stand so far behind a net: the first row, and row after row.
const BEHIND_NET: float = 2.2
const ROWS_APART: float = 1.0
const ROWS: int = 3
## Nobody stands where the ground is steeper than this, metres up for each metre.
const TOO_STEEP: float = 0.75
## No net so near to the bridge, metres.
const BRIDGE_CLEAR: float = 14.0


## x = metres down, y = metres aside, z = half the opening.
static func gates(course: SkiCourse) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var apart: float = DownhillRun.feel(course, "gates_apart")
	var widest: float = DownhillRun.feel(course, "gate_open")
	var down: float = course.marks[&"start"] + apart * 0.6
	while down < course.marks[&"finish"] - 25.0:
		var free: float = course.half_at(down)
		var open: float = minf(widest, free - PisteGate.CLOTH - 1.0)
		if open < LEAST_OPEN or _is_in_the_air(course, down) or _at_bridge(course, down):
			down += 8.0
			continue
		var room: float = maxf(free - open - PisteGate.CLOTH - 1.0, 0.0)
		found.append(Vector3(down, clampf(turn_at(course, down) * SHARP, -1.0, 1.0) * room * TO_THE_INSIDE, open))
		down += apart
	return found


static func _is_in_the_air(course: SkiCourse, down: float) -> bool:
	for mark: Dictionary in course.card.get("marks", []):
		var edge: float = course.marks[StringName(mark.id)]
		if mark.get("edge", false) and down > edge - EDGE_CLEAR.x and down < edge + EDGE_CLEAR.y:
			return true
	return false


## How much the way turns to the right, 1 / metres.
static func turn_at(course: SkiCourse, down: float) -> float:
	return course.ahead_at(down - 12.0).angle_to(course.ahead_at(down + 12.0)) / 24.0


## Lines on the ground along which nets stand.
static func nets(course: SkiCourse) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	var shape: TerrainShape = TerrainShape.shared()
	var finish: float = course.marks[&"finish"]
	var count: int = int((finish + FINISH_NET.y) / STEP)
	for side: float in [-1.0, 1.0]:
		var wanted := PackedByteArray()
		wanted.resize(count)
		for i: int in count:
			var down: float = i * STEP
			if down > finish - FINISH_NET.x:
				wanted[i] = 1
			elif turn_at(course, down) * side < -1.0 / SHARP or _drop(course, shape, down, side) > DROP:
				for k: int in range(maxi(i - int(NET_BEFORE / STEP), 0), mini(i + int(NET_AFTER / STEP), count)):
					wanted[k] = 1
		var line := PackedVector2Array()
		for i: int in count + 1:
			if i < count and wanted[i] == 1 and not _at_bridge(course, i * STEP):
				line.append(_beside(course, i * STEP, side * net_out(course, i * STEP)))
				continue
			if line.size() > 3:
				lines.append(line)
			line = PackedVector2Array()
	var across := PackedVector2Array()
	var half: float = course.half_at(course.long) + NET_OUT
	for aside: float in [-half, 0.0, half]:
		across.append(_beside(course, course.long + END_NET, aside))
	lines.append(across)
	return lines


## Where spectators stand, a crowd for each entry of "crowds" of the course: mark, metres after
## it from and to, how many. Always behind a net; x, height, z and the direction they look.
static func crowds(course: SkiCourse, lines: Array[PackedVector2Array]) -> Array[PackedVector4Array]:
	var found: Array[PackedVector4Array] = []
	var shape: TerrainShape = TerrainShape.shared()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1930
	for wish: Array in course.card.get("crowds", []):
		var from: float = course.marks[StringName(wish[0])] + wish[1]
		var to: float = course.marks[StringName(wish[0])] + wish[2]
		var places: Array[Vector4] = []
		for line: PackedVector2Array in lines:
			# Along the whole line, not only at its corners; not at its very ends.
			for i: int in range(1, line.size() - 2):
				var at: Vector2 = course.nearest(line[i].x, line[i].y)
				if at == Vector2.INF or at.x < from or at.x > to:
					continue
				var along: Vector2 = line[i + 1] - line[i]
				var out: Vector2 = Vector2(-along.y, along.x).normalized()
				if (line[i] - course.middle(at.x)).dot(out) < 0.0:
					out = -out
				for k: int in int(along.length() / 0.8):
					for row: int in ROWS:
						var spot: Vector2 = line[i] + along * (k + rng.randf_range(0.2, 0.8)) * 0.8 / along.length() + out * (BEHIND_NET + ROWS_APART * (row + rng.randf_range(-0.2, 0.2)))
						if _can_stand(course, shape, spot, out):
							places.append(Vector4(spot.x, shape.height_at(spot.x, spot.y), spot.y, atan2(out.x, out.y)))
		var spots := PackedVector4Array()
		for n: int in mini(int(wish[3]), places.size()):
			spots.append(places.pop_at(rng.randi() % places.size()))
		found.append(spots)
	return found


static func _can_stand(course: SkiCourse, shape: TerrainShape, spot: Vector2, out: Vector2) -> bool:
	if absf(shape.height_at(spot.x + out.x, spot.y + out.y) - shape.height_at(spot.x - out.x, spot.y - out.y)) > TOO_STEEP * 2.0:
		return false
	# Not on another part of the course either.
	var at: Vector2 = course.nearest(spot.x, spot.y)
	return at == Vector2.INF or absf(at.y) > course.half_at(at.x) + 2.0


## From the middle of the piste to its nets, metres.
static func net_out(course: SkiCourse, down: float) -> float:
	var room: float = 0.0
	for mark: Dictionary in course.card.get("marks", []):
		if mark.get("edge", false):
			var after: float = down - course.marks[StringName(mark.id)]
			room = maxf(room, smoothstep(-LANDING.x - SWINGS, -LANDING.x, after) * (1.0 - smoothstep(LANDING.y - SWINGS, LANDING.y, after)))
	return course.half_at(down) + NET_OUT + LANDING_OUT * room


static func _beside(course: SkiCourse, down: float, aside: float) -> Vector2:
	var ahead: Vector2 = course.ahead_at(down)
	return course.middle(down) + Vector2(-ahead.y, ahead.x) * aside


static func _drop(course: SkiCourse, shape: TerrainShape, down: float, side: float) -> float:
	var out: float = net_out(course, down)
	var near: Vector2 = _beside(course, down, side * out)
	var far: Vector2 = _beside(course, down, side * (out + DROP_ASIDE))
	return shape.height_at(near.x, near.y) - shape.height_at(far.x, far.y)


static func _at_bridge(course: SkiCourse, down: float) -> bool:
	if not course.card.has("bridge"):
		return false
	return absf(down - course.marks[StringName(course.card.bridge.at)] - float(course.card.bridge.after)) < BRIDGE_CLEAR
