class_name SkiCourse
extends RefCounted
## A downhill course on real land, from data/ski/<id>.json: its middle line, how
## wide it is groomed, and how the snow lies on it. All in metres of the place
## (x east, z south); `down` is metres along the line. Read by any core.

const FOLDER: String = "res://data/ski/"
## The line is kept in points so far apart, metres.
const APART: float = 2.0
## Beside the groomed snow the piste runs out into the open slope over so many metres.
const RUNS_OUT: float = 9.0
## Bumps shorter than this along the way are combed out, metres; less at the named edges.
const COMBED: float = 9.0
const COMBED_AT_EDGE: float = 3.0
const EDGE_REACH: float = 30.0
## Never leans further aside than this, rise over run.
const MOST_LEAN: float = 0.34
## Bends between these radii are built up more and more, metres, where the course sets
## `off_camber`: in a bend the snow falls outwards no more than that, rise over run.
const BUILT := Vector2(420.0, 220.0)
## The nearest point is looked up in cells of this size, for land this near, metres.
const CELL: float = 16.0
const FAR: float = 72.0

var id: String
var card: Dictionary
## Points, half widths, heights and lean to the right for every APART metres.
var line := PackedVector2Array()
var half := PackedFloat32Array()
var heights := PackedFloat32Array()
var leans := PackedFloat32Array()
var long: float = 0.0
## Named places of the course: name -> metres down.
var marks: Dictionary[StringName, float] = {}

var _cells: Dictionary[Vector2i, int] = {}
## Stretches of other snow: from, to, kind.
var _patches: Array[Vector3] = []


## zero: Swiss coordinates of x = 0, z = 0.
func _init(p_id: String, zero: Vector2) -> void:
	id = p_id
	card = (load(FOLDER + id + ".json") as JSON).data
	var points: Array = card.line
	var curve := Curve2D.new()
	curve.bake_interval = 1.0
	var given := PackedVector2Array()
	for p: Array in points:
		given.append(Vector2(p[0] - zero.x, zero.y - p[1]))
	for i: int in given.size():
		var bend: Vector2 = (given[mini(i + 1, given.size() - 1)] - given[maxi(i - 1, 0)]) / 6.0
		curve.add_point(given[i], -bend, bend)
	long = floorf(curve.get_baked_length() / APART) * APART
	var at_point := PackedFloat32Array()
	for p: Vector2 in given:
		at_point.append(curve.get_closest_offset(p))
	var k: int = 0
	for i: int in int(long / APART) + 1:
		var down: float = i * APART
		line.append(curve.sample_baked(down, true))
		while k < at_point.size() - 2 and down > at_point[k + 1]:
			k += 1
		half.append(lerpf(points[k][2], points[k + 1][2], smoothstep(at_point[k], at_point[k + 1], down)))
	for mark: Dictionary in card.get("marks", []):
		marks[StringName(mark.id)] = curve.get_closest_offset(Vector2(mark.at[0] - zero.x, zero.y - mark.at[1]))
	for patch: Dictionary in card.get("snow", []):
		var from: float = marks[StringName(patch.from)] + float(patch.get("after", 0.0))
		_patches.append(Vector3(from, from + float(patch.long), SkiSnow.Kind.get(patch.kind)))
	_sort_into_cells()


func _sort_into_cells() -> void:
	var closest: Dictionary[Vector2i, float] = {}
	var reach: int = ceili(FAR / CELL)
	for i: int in range(0, line.size(), 4):
		var home := Vector2i((line[i] / CELL).floor())
		for cz: int in range(-reach, reach + 1):
			for cx: int in range(-reach, reach + 1):
				var cell: Vector2i = home + Vector2i(cx, cz)
				var away: float = line[i].distance_squared_to((Vector2(cell) + Vector2(0.5, 0.5)) * CELL)
				if away < closest.get(cell, INF):
					closest[cell] = away
					_cells[cell] = i


# --- Where ------------------------------------------------------------------------------

## The middle of the piste; beyond both ends it goes straight on.
func middle(down: float) -> Vector2:
	var last: int = line.size() - 1
	if down <= 0.0:
		return line[0] + (line[0] - line[1]) / APART * -down
	if down >= long:
		return line[last] + (line[last] - line[last - 1]) / APART * (down - long)
	var i: int = mini(int(down / APART), last - 1)
	return line[i].lerp(line[i + 1], down / APART - i)


func ahead_at(down: float) -> Vector2:
	return (middle(down + 3.0) - middle(down - 3.0)).normalized()


## x = metres down, y = metres aside, right is positive. INF = far from the course.
func nearest(x: float, z: float) -> Vector2:
	var at := Vector2(x, z)
	var i: int = _cells.get(Vector2i((at / CELL).floor()), -1)
	if i < 0:
		return Vector2.INF
	var best: float = at.distance_squared_to(line[i])
	for step: int in [8, 3, 1]:
		var goes_on: bool = true
		while goes_on:
			goes_on = false
			for next: int in [i - step, i + step]:
				if next >= 0 and next < line.size():
					var away: float = at.distance_squared_to(line[next])
					if away < best:
						best = away
						i = next
						goes_on = true
	var a: int = clampi(i, 1, line.size() - 2)
	var way: Vector2 = (line[a + 1] - line[a - 1]).normalized()
	var off: Vector2 = at - line[a]
	return Vector2(a * APART + off.dot(way), off.dot(Vector2(-way.y, way.x)))


func half_at(down: float) -> float:
	var i: float = clampf(down / APART, 0.0, half.size() - 1.001)
	return lerpf(half[int(i)], half[int(i) + 1], i - int(i))


func height_at(down: float, aside: float) -> float:
	var i: float = clampf(down / APART, 0.0, heights.size() - 1.001)
	return lerpf(heights[int(i)] + leans[int(i)] * aside, heights[int(i) + 1] + leans[int(i) + 1] * aside, i - int(i))


# --- Snow -------------------------------------------------------------------------------

## Combs the piste over the ground: `ground` is func(x, z) -> height.
func groom(ground: Callable) -> void:
	var raw := PackedFloat32Array()
	var lean := PackedFloat32Array()
	for i: int in line.size():
		var way: Vector2 = ahead_at(i * APART)
		var right := Vector2(-way.y, way.x)
		var sum: float = 0.0
		var side: float = 0.0
		var wide: float = 0.0
		for k: int in range(-3, 4):
			var off: float = half[i] * k / 3.0
			var p: Vector2 = line[i] + right * off
			var h: float = ground.call(p.x, p.y)
			sum += h
			side += h * off
			wide += off * off
		raw.append(sum / 7.0)
		lean.append(clampf(side / wide, -MOST_LEAN, MOST_LEAN))
	heights.resize(raw.size())
	leans.resize(raw.size())
	for i: int in raw.size():
		heights[i] = _smooth(raw, i, _combed_at(i * APART))
		leans[i] = _smooth(lean, i, 12.0)
	if card.has("off_camber"):
		_build_up_bends(float(card.off_camber))
	for flat: Dictionary in card.get("flat", []):
		# Here people have built up the snow: it leans no further aside than this.
		var from: float = marks[StringName(flat.from)] + float(flat.get("after", 0.0))
		for i: int in raw.size():
			var share: float = smoothstep(from, from + 40.0, i * APART) * smoothstep(from + float(flat.long) + 40.0, from + float(flat.long), i * APART)
			leans[i] = lerpf(leans[i], clampf(leans[i], -float(flat.lean), float(flat.lean)), share)


## Snow is pushed to the outside of the bends, so that they carry the skier.
func _build_up_bends(most: float) -> void:
	var built := PackedFloat32Array()
	for i: int in leans.size():
		# Positive = to the right; then the right side should not be the higher one.
		var turn: float = ahead_at(i * APART - 16.0).angle_to(ahead_at(i * APART + 16.0)) / 32.0
		var outwards: float = leans[i] * signf(turn)
		var share: float = smoothstep(1.0 / BUILT.x, 1.0 / BUILT.y, absf(turn))
		built.append(leans[i] if outwards <= most else lerpf(leans[i], most * signf(turn), share))
	for i: int in leans.size():
		leans[i] = _smooth(built, i, 10.0)


## Edges named in the card stay sharp.
func _combed_at(down: float) -> float:
	var reach: float = COMBED
	for mark: Dictionary in card.get("marks", []):
		if mark.get("edge", false):
			reach = minf(reach, lerpf(COMBED_AT_EDGE, COMBED, smoothstep(EDGE_REACH * 0.5, EDGE_REACH, absf(marks[StringName(mark.id)] - down))))
	return reach


static func _smooth(values: PackedFloat32Array, i: int, reach: float) -> float:
	var sum: float = 0.0
	var weight: float = 0.0
	# Evenly to both sides, or start and finish would bend.
	var most: int = mini(ceili(reach * 2.0 / APART), mini(i, values.size() - 1 - i))
	for k: int in range(-most, most + 1):
		var w: float = exp(-0.5 * pow(k * APART / reach, 2.0))
		sum += values[i + k] * w
		weight += w
	return sum / weight


## The ground here once the piste lies on it.
func groomed(x: float, z: float, height: float) -> float:
	var at: Vector2 = nearest(x, z)
	if at == Vector2.INF or at.x < -20.0 or at.x > long + 20.0:
		return height
	var out: float = absf(at.y) - half_at(at.x) - 1.5
	if out > RUNS_OUT * 2.0:
		return height
	var snow_high: float = height_at(at.x, at.y)
	# A higher step beside the piste runs out further.
	var reach: float = clampf(absf(snow_high - height) * 1.4, RUNS_OUT * 0.5, RUNS_OUT * 2.0)
	var ends: float = smoothstep(-20.0, 0.0, at.x) * smoothstep(long + 20.0, long, at.x)
	return lerpf(height, snow_high, smoothstep(reach, 0.0, out) * ends)


## Kinds of snow for SkiSnow; -1 beside the piste.
func snow(x: float, z: float) -> int:
	var at: Vector2 = nearest(x, z)
	if at == Vector2.INF or at.x < -20.0 or at.x > long + 20.0 or absf(at.y) > half_at(at.x):
		return -1
	for patch: Vector3 in _patches:
		if at.x > patch.x and at.x < patch.y:
			return int(patch.z)
	return SkiSnow.Kind.GROOMED
