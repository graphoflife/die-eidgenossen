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
