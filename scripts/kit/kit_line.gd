class_name KitLine
extends RefCounted
## One smooth line on the land, cut into cross-sections. Whatever is built along it
## takes height, side and direction from the cross-sections, so neighbouring pieces
## share their corners: no gaps, no offsets.

## Corners sharper than this get no longer mitre.
const LONGEST_MITRE: float = 1.6

var points := PackedVector2Array()
## To the right of the walk, stretched at bends so that a parallel line keeps its distance.
var sides := PackedVector2Array()
## Height at every cross-section, see level().
var heights := PackedFloat32Array()
## Metres walked from the beginning.
var walked := PackedFloat32Array()


func _init(line: PackedVector2Array, gap: float = 1.0, rounded: bool = true) -> void:
	points = GradedWay.even_steps(GradedWay.round_off(line) if rounded else line, gap, not rounded)
	_measure()


## A line that keeps to the right of another one, or to the left if negative.
static func beside(line: PackedVector2Array, away: float) -> PackedVector2Array:
	var made := KitLine.new(line, 2.0)
	var found := PackedVector2Array()
	for i: int in made.points.size():
		found.append(made.points[i] + made.sides[i] * away)
	return found


func _measure() -> void:
	sides.resize(points.size())
	walked.resize(points.size())
	var long: float = 0.0
	for i: int in points.size():
		var before: Vector2 = (points[i] - points[maxi(i - 1, 0)]).normalized()
		var after: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[i]).normalized()
		if before == Vector2.ZERO:
			before = after
		if after == Vector2.ZERO:
			after = before
		var way: Vector2 = (before + after).normalized()
		if way == Vector2.ZERO:
			way = after
		# In our maps y points south, so this is the right hand.
		var side := Vector2(-way.y, way.x)
		var square := Vector2(-after.y, after.x)
		sides[i] = side * minf(1.0 / maxf(side.dot(square), 0.1), LONGEST_MITRE)
		if i > 0:
			long += points[i - 1].distance_to(points[i])
		walked[i] = long


func size() -> int:
	return points.size()


## Takes the height at each cross-section from `ask`, evens it out over `reach` metres
## and never lets it rise by more than `grade` per metre.
func level(ask: Callable, reach: float = 8.0, grade: float = 0.06) -> void:
	heights.resize(points.size())
	for i: int in points.size():
		heights[i] = ask.call(i)
	even_out(reach, grade)


func even_out(reach: float, grade: float) -> void:
	var raw: PackedFloat32Array = heights.duplicate()
	for i: int in raw.size():
		var sum: float = 0.0
		var weight: float = 0.0
		for way: int in [-1, 1]:
			var k: int = i if way > 0 else i - 1
			while k >= 0 and k < raw.size() and absf(walked[k] - walked[i]) <= reach:
				var share: float = 1.0 - absf(walked[k] - walked[i]) / (reach + 0.01)
				sum += raw[k] * share
				weight += share
				k += way
		heights[i] = sum / weight
	for i: int in range(1, heights.size()):
		var most: float = (walked[i] - walked[i - 1]) * grade
		heights[i] = clampf(heights[i], heights[i - 1] - most, heights[i - 1] + most)


## Never below what `ask` gave, rises and falls by at most `grade` per metre: the
## upper hull of the land, for paving that must cover it.
func level_over(ask: Callable, grade: float = 0.05) -> void:
	heights.resize(points.size())
	for i: int in points.size():
		heights[i] = ask.call(i)
	for i: int in range(1, heights.size()):
		heights[i] = maxf(heights[i], heights[i - 1] - (walked[i] - walked[i - 1]) * grade)
	for i: int in range(heights.size() - 2, -1, -1):
		heights[i] = maxf(heights[i], heights[i + 1] - (walked[i + 1] - walked[i]) * grade)


## A line that runs along at that distance. Where it would fold back in a sharp
## bend its points fall together.
func parallel(away: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i: int in points.size():
		var spot: Vector2 = points[i] + sides[i] * away
		if i > 0 and (spot - found[i - 1]).dot(points[i] - points[i - 1]) <= 0.0:
			spot = found[i - 1]
		found.append(spot)
	return found


func way_at(i: int) -> Vector2:
	return (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()


## A point beside the line, at a height over that of the line.
func at(i: int, away: float, up: float = 0.0) -> Vector3:
	var spot: Vector2 = points[i] + sides[i] * away
	return Vector3(spot.x, (heights[i] if not heights.is_empty() else 0.0) + up, spot.y)
