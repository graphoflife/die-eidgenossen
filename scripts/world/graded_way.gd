class_name GradedWay
extends RefCounted
## One lane, path or street as people have built it: a rounded course and a
## calm height profile. WayGrader cuts it into the land, Trodden paints it,
## WayWorks adds walls and steps.

enum Kind { CART, FOOT, STREET }

const CART_GRADE: float = 0.12
const FOOT_GRADE: float = 0.34
const STREET_GRADE: float = 0.42      ## steeper streets have steps
## Bumps shorter than this disappear, metres.
const CART_CALM: float = 9.0
const FOOT_CALM: float = 5.0
## Nobody digs deeper or heaps up more than this; a steeper lane stays steep.
const CART_DIG: float = 1.9
const FOOT_DIG: float = 2.3
## Middle of a wheel track, metres from the centre of the lane.
const TRACK: float = 0.76
const STEP: float = 2.0               ## metres between the points of a line
const BANK: float = 1.05              ## slope of a cut bank, 1 = 45 degrees
const BANK_CALM: float = 14.0
const FILL: float = 0.75              ## slope of heaped-up earth

var kind: Kind
var line: PackedVector2Array
## Height of the way at each point, and how much the land beside it tilts:
## positive = it rises to the right.
var heights := PackedFloat32Array()
var tilts := PackedFloat32Array()
## Least slope of the banks beside each point. Changes slowly along the way, or
## the banks would get teeth.
var steepness := PackedFloat32Array()
## Half of the level strip.
var half: float
## Middle of the wheel tracks, metres from the centre; 0 = no wheels.
var track: float = 0.0
## See CART_DIG.
var dig: float
## Half width of the bare ground.
var tread: float


func _init(points: PackedVector2Array, way_kind: Kind, half_width: float, rounded: bool = true) -> void:
	kind = way_kind
	half = half_width
	dig = FOOT_DIG if kind == Kind.FOOT else CART_DIG
	line = even_steps(round_off(points) if rounded else points, STEP, not rounded)
	match kind:
		Kind.CART:
			track = TRACK
			tread = track + 0.24
		Kind.FOOT:
			tread = half_width - 0.8
		Kind.STREET:
			tread = half_width


## Cuts the corners (Chaikin), so that bends become round.
static func round_off(points: PackedVector2Array) -> PackedVector2Array:
	for turn: int in 3:
		var next := PackedVector2Array([points[0]])
		for i: int in points.size() - 1:
			if i > 0:
				next.append(points[i].lerp(points[i + 1], 0.25))
			if i < points.size() - 2:
				next.append(points[i].lerp(points[i + 1], 0.75))
		next.append(points[-1])
		points = next
	return points


## The same course with a point about every `gap` metres.
static func even_steps(points: PackedVector2Array, gap: float, keep_corners: bool = false) -> PackedVector2Array:
	var result := PackedVector2Array([points[0]])
	if keep_corners:
		for i: int in points.size() - 1:
			var parts: int = maxi(roundi(points[i].distance_to(points[i + 1]) / gap), 1)
			for k: int in parts:
				result.append(points[i].lerp(points[i + 1], float(k + 1) / parts))
		return result
	var length: float = 0.0
	for i: int in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	var count: int = maxi(roundi(length / gap), 1)
	var way: float = 0.0
	for i: int in points.size() - 1:
		var part: float = points[i].distance_to(points[i + 1])
		while result.size() < count and result.size() * length / count <= way + part:
			result.append(points[i].lerp(points[i + 1], (result.size() * length / count - way) / maxf(part, 0.0001)))
		way += part
	result.append(points[-1])
	return result


## Finds the heights: calm, never steeper than allowed as long as that needs
## no deep digging, and exactly on the ground at both ends.
func survey(shape: TerrainShape) -> void:
	var count: int = line.size()
	var ground := PackedFloat32Array()
	tilts.resize(count)
	for i: int in count:
		ground.append(shape.way_ground(line[i].x, line[i].y))
		var beside: Vector2 = right_at(i) * (half + 2.5)
		tilts[i] = (shape.height_at(line[i].x + beside.x, line[i].y + beside.y) - shape.height_at(line[i].x - beside.x, line[i].y - beside.y)) / (beside.length() * 2.0)
	var on_foot: bool = kind == Kind.FOOT
	var calm: PackedFloat32Array = _average(_average(ground, FOOT_CALM if on_foot else CART_CALM), FOOT_CALM if on_foot else CART_CALM)
	for i: int in count:
		# Digging into the slope is easier than heaping up below it.
		calm[i] -= minf(absf(tilts[i]), 0.8) * half * 0.35
	var grade: float = [CART_GRADE, FOOT_GRADE, STREET_GRADE][kind]
	var level: PackedFloat32Array = _limit_grade(calm, grade)
	for i: int in count:
		level[i] = clampf(level[i], ground[i] - dig, ground[i] + dig * 0.7)
	level = _average(level, 3.0 if on_foot else CART_CALM)
	_pin(level, ground[0], ground[-1])
	heights = level
	tilts = _average(tilts, 4.0)
	steepness.resize(count)
	for i: int in count:
		steepness[i] = absf(tilts[i]) * 1.5
	steepness = _average(_average(steepness, BANK_CALM), BANK_CALM)


func right_at(i: int) -> Vector2:
	var along: Vector2 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
	return Vector2(-along.y, along.x).normalized()


## Rise per metre, positive = uphill along the line.
func grade_at(i: int) -> float:
	var a: int = maxi(i - 1, 0)
	var b: int = mini(i + 1, line.size() - 1)
	return (heights[b] - heights[a]) / maxf(line[a].distance_to(line[b]), 0.1)


## Mean of the neighbours up to `reach` metres away.
func _average(values: PackedFloat32Array, reach: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var window: int = maxi(roundi(reach / maxf(line[0].distance_to(line[1]), 0.5)), 1)
	for i: int in values.size():
		# The same number on both sides, so slopes stay where they are.
		var side: int = mini(window, mini(i, values.size() - 1 - i))
		var sum: float = 0.0
		for k: int in range(i - side, i + side + 1):
			sum += values[k]
		result.append(sum / (side * 2 + 1))
	return result


## Middle between the lowest line above and the highest line below the values
## that both keep to the grade: cuts hilltops and fills dips alike.
func _limit_grade(values: PackedFloat32Array, grade: float) -> PackedFloat32Array:
	var above: PackedFloat32Array = values.duplicate()
	var below: PackedFloat32Array = values.duplicate()
	for i: int in range(1, values.size()):
		var rise: float = line[i].distance_to(line[i - 1]) * grade
		above[i] = maxf(above[i], above[i - 1] - rise)
		below[i] = minf(below[i], below[i - 1] + rise)
	for i: int in range(values.size() - 2, -1, -1):
		var rise: float = line[i].distance_to(line[i + 1]) * grade
		above[i] = maxf(above[i], above[i + 1] - rise)
		below[i] = minf(below[i], below[i + 1] + rise)
	for i: int in values.size():
		values[i] = (above[i] + below[i]) * 0.5
	return values


## Junctions and doorsteps keep their height; the difference fades out.
func _pin(level: PackedFloat32Array, first: float, last: float) -> void:
	var from_start: float = first - level[0]
	var from_end: float = last - level[-1]
	var length: float = 0.0
	var way := PackedFloat32Array([0.0])
	for i: int in range(1, line.size()):
		length += line[i].distance_to(line[i - 1])
		way.append(length)
	for i: int in line.size():
		level[i] += from_start * (1.0 - smoothstep(0.0, minf(4.0 + absf(from_start) * 9.0, length), way[i]))
		level[i] += from_end * (1.0 - smoothstep(0.0, minf(4.0 + absf(from_end) * 9.0, length), length - way[i]))
