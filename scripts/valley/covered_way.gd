class_name CoveredWay
extends RefCounted
## One passage under the rock: hole, tunnel, hall or cave. The land has one height per spot,
## so the passage is dug as an open trench, and ValleyCaves lays the old surface over it as
## a lid and lines the passage with rock. Whoever asks for heights or water gets the right answer inside.
##
## Data: "caves" in data/valley/land.json, rows of [x, z, floor, ceiling, half width] along the
## middle, metres, heights from the square. A ceiling below the level of the lake is under water.

const REACH: int = 13          ## furthest from the middle that is looked at, metres
## The trench is so much wider than the passage: the rock that lines it hides its walls.
const SPARE: float = 2.0
## Dips in the way to it are filled up to this depth, metres.
const FILLS: float = 2.5

var id: String
var sections: Array[PackedFloat32Array] = []
## Grid points of the land that were dug, each with the ground there before.
var dug: Dictionary[Vector2i, float] = {}
## The box around it on the ground, metres.
var box: Rect2

var _wobble := FastNoiseLite.new()


func _init(name_of: String, rows: Array) -> void:
	id = name_of
	for row: Array in rows:
		sections.append(PackedFloat32Array(row))
	box = Rect2(sections[0][0], sections[0][1], 0.0, 0.0)
	for row: PackedFloat32Array in sections:
		box = box.expand(Vector2(row[0], row[1]))
	box = box.grow(REACH)
	_wobble.frequency = 0.16
	_wobble.seed = id.hash()


## x = metres from the middle, y = floor, z = ceiling, w = half width. Before and behind the ends x is INF.
func at(spot: Vector2) -> Vector4:
	var best := Vector4(INF, 0.0, 0.0, 1.0)
	for i: int in sections.size() - 1:
		var a: PackedFloat32Array = sections[i]
		var b: PackedFloat32Array = sections[i + 1]
		var from := Vector2(a[0], a[1])
		var stretch: Vector2 = Vector2(b[0], b[1]) - from
		var part: float = (spot - from).dot(stretch) / stretch.length_squared()
		if (i == 0 and part < 0.0) or (i == sections.size() - 2 and part > 1.0):
			continue
		part = clampf(part, 0.0, 1.0)
		var off: float = spot.distance_to(from + stretch * part)
		if off < best.x:
			part = smoothstep(0.0, 1.0, part)
			best = Vector4(off, lerpf(a[2], b[2], part), lerpf(a[3], b[3], part), lerpf(a[4], b[4], part))
	best.w += _wobble.get_noise_2dv(spot) * 0.9
	return best


func is_inside(spot: Vector2) -> bool:
	if not box.has_point(spot):
		return false
	var here: Vector4 = at(spot)
	return here.x < here.w + SPARE


func floor_at(spot: Vector2, here: Vector4) -> float:
	return here.y + 0.5 * pow(clampf(here.x / here.w, 0.0, 1.0), 3.0) + _wobble.get_noise_2dv(spot * 2.7) * 0.10


## The middle of the passage so many metres from its beginning: [place, floor, ceiling, half width].
func along(metres: float) -> Array:
	for i: int in sections.size() - 1:
		var a: PackedFloat32Array = sections[i]
		var b: PackedFloat32Array = sections[i + 1]
		var from := Vector2(a[0], a[1])
		var to := Vector2(b[0], b[1])
		var reach: float = from.distance_to(to)
		if metres <= reach or i == sections.size() - 2:
			var part: float = clampf(metres / reach, 0.0, 1.0)
			var eased: float = smoothstep(0.0, 1.0, part)
			return [from.lerp(to, part), lerpf(a[2], b[2], eased), lerpf(a[3], b[3], eased), lerpf(a[4], b[4], eased)]
		metres -= reach
	return []


func length() -> float:
	var sum: float = 0.0
	for i: int in sections.size() - 1:
		sum += Vector2(sections[i][0], sections[i][1]).distance_to(Vector2(sections[i + 1][0], sections[i + 1][1]))
	return sum


## Digs the trench into the stored heights of the land.
func dig(heights: PackedFloat32Array, level: float) -> void:
	var begin := Vector2(sections[0][0], sections[0][1])
	var ahead: Vector2 = begin.direction_to(Vector2(sections[1][0], sections[1][1]))
	for iz: int in range(floori(box.position.y), ceili(box.end.y) + 1):
		for ix: int in range(floori(box.position.x), ceili(box.end.x) + 1):
			var spot := Vector2(ix, iz)
			var here: Vector4 = at(spot)
			if here.x >= here.w + SPARE:
				continue
			var index: int = (iz + int(TerrainShape.HALF)) * TerrainShape.RES + ix + int(TerrainShape.HALF)
			var bottom: float = level + floor_at(spot, here)
			if absf(bottom - heights[index]) < FILLS:
				# In the open the way to the passage runs out softly into the grass.
				var soft: float = smoothstep(here.w + SPARE, here.w * 0.7, here.x) * smoothstep(0.0, 4.0, (spot - begin).dot(ahead))
				bottom = lerpf(heights[index], bottom, soft)
			if bottom < heights[index]:
				dug[Vector2i(ix, iz)] = heights[index]
				heights[index] = bottom
			elif bottom - heights[index] < FILLS:
				# Belongs to the trench too, or the lid would come down here and close the opening.
				dug[Vector2i(ix, iz)] = heights[index]
				heights[index] = bottom
