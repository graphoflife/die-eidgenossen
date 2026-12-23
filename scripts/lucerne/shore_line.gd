class_name ShoreLine
extends RefCounted
## The edge of the water along the town, one point per metre, cut into
## stretches with their kind of bank (see GroundsPlan).

const STEP: float = 1.0

class Stretch:
	var from: int
	var to: int
	var edge: GroundsPlan.Edge

var points := PackedVector2Array()
## Unit vectors from the water to the land.
var inland := PackedVector2Array()
var stretches: Array[Stretch] = []


static func north(shape: LucerneShape) -> ShoreLine:
	return ShoreLine.new(shape, GroundsPlan.NORTH_FROM, GroundsPlan.NORTH_FRONT)


static func south(shape: LucerneShape) -> ShoreLine:
	return ShoreLine.new(shape, GroundsPlan.SOUTH_FROM, GroundsPlan.SOUTH_FRONT)


## Follows the shore eastwards from a point near it.
func _init(shape: LucerneShape, from: Vector2, plan: Array[Array]) -> void:
	var at: Vector2 = from
	var ahead := Vector2.RIGHT
	var last: Vector2 = plan[-1][0]
	for i: int in 700:
		var slope: Vector2
		for turn: int in 3:
			slope = Vector2(shape.lake_distance(at.x + 0.2, at.y) - shape.lake_distance(at.x - 0.2, at.y), shape.lake_distance(at.x, at.y + 0.2) - shape.lake_distance(at.x, at.y - 0.2)).normalized()
			at -= slope * shape.lake_distance(at.x, at.y)
		points.append(at)
		inland.append(slope)
		if i > 10 and at.distance_to(last) < 6.0 and points[i - 1].distance_to(last) < at.distance_to(last):
			break
		var along: Vector2 = slope.orthogonal()
		ahead = along if along.dot(ahead) > 0.0 else -along
		at += ahead * STEP
	# Corners in the shore are rounded, so that walls do not break there.
	for turn: int in 3:
		var smooth: PackedVector2Array = inland.duplicate()
		for i: int in range(1, inland.size() - 1):
			smooth[i] = (inland[i - 1] + inland[i] * 2.0 + inland[i + 1]).normalized()
		inland = smooth
	var start: int = 0
	for entry: Array in plan:
		var stretch := Stretch.new()
		stretch.from = start
		stretch.to = mini(maxi(nearest(entry[0]), start + 1), points.size() - 1)
		stretch.edge = entry[1]
		stretches.append(stretch)
		start = stretch.to


func nearest(at: Vector2) -> int:
	var best: int = 0
	for i: int in points.size():
		if points[i].distance_squared_to(at) < points[best].distance_squared_to(at):
			best = i
	return best


## Point beside the shore: positive = on land.
func beside(i: int, away: float) -> Vector2:
	return points[i] + inland[i] * away
