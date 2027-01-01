class_name Rivers
extends RefCounted
## One river of the big map in the current year. data/land/rivers.json holds
## them all, laid out by tools/find_rivers.py:
##   name, from, to (as in Regions), width and depth in metres, note,
##   points = [east, north, height of the surface above the sea], source first;
##            a point can add its own width and depth, see tools/lay_rivers.gd.

const FILE: String = "res://data/land/rivers.json"

var name: String
var width: float
var depth: float
var points := PackedVector2Array()
var levels := PackedFloat32Array()
var widths := PackedFloat32Array()
var depths := PackedFloat32Array()
var box := Rect2()


static func valid() -> Array[Rivers]:
	var found: Array[Rivers] = []
	if not ResourceLoader.exists(FILE):
		return found
	for data: Dictionary in (load(FILE) as JSON).data:
		if WorldTime.holds(data):
			found.append(Rivers.new(data))
	return found


func _init(data: Dictionary) -> void:
	name = data.name
	width = data.width
	depth = data.depth
	for point: Array in data.points:
		points.append(Vector2(point[0], point[1]))
		levels.append(point[2])
		widths.append(point[3] if point.size() > 3 else width)
		depths.append(point[4] if point.size() > 4 else depth)
	box = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		box = box.expand(point)


## The same river with its surface on the measured heights, inside this square of Swiss coordinates:
## the lowest ground across the bed, and never uphill. A single low point does not count, or it would
## pull down all the rest of the river.
## modelled: squares counted from zero in which the river stays as it is.
func laid_on(known: TrueHeights, square: Rect2, zero := Vector2.ZERO, modelled := PackedVector3Array()) -> Rivers:
	var data: Dictionary = {"name": name, "width": width, "depth": depth, "points": []}
	var beds := PackedFloat32Array()
	for i: int in points.size():
		beds.append(_bed(known, i) if square.has_point(points[i]) and known.has(points[i].x, points[i].y) else NAN)
	var lowest: float = INF
	for i: int in points.size():
		var level: float = levels[i]
		if not is_nan(beds[i]):
			var around: Array[float] = []
			for k: int in range(maxi(i - 1, 0), mini(i + 2, points.size())):
				if not is_nan(beds[k]):
					around.append(beds[k])
			around.sort()
			var share: float = ModelledSquares.free_share(modelled, points[i].x - zero.x, zero.y - points[i].y)
			if share > 0.0:
				lowest = minf(lowest, around[around.size() >> 1])
				level = lerpf(level, lowest, share)
		data.points.append([points[i].x, points[i].y, level, widths[i], depths[i]])
	return Rivers.new(data)


## Lowest ground across the bed at this point.
func _bed(known: TrueHeights, i: int) -> float:
	var flows: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
	var lowest: float = INF
	for side: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		var at: Vector2 = points[i] + flows.orthogonal() * widths[i] * side
		lowest = minf(lowest, known.height_at(at.x, at.y))
	return lowest
