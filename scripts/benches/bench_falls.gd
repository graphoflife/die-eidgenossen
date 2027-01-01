class_name BenchFalls
extends FarFalls
## The waterfalls on the far walls, as named in the card of the bench: [point, unused, width of the lip in metres].
## Each begins at its point and follows the steepest way down the heights that are drawn, to the lake or to level ground.

const PART: float = 10.0        ## metres between two bends
const FEEL: float = 12.0        ## so far around a point the slope is measured
const WIDE: float = 60.0        ## the same, to get out of a hollow
const LEVEL: float = 0.035      ## less slope than this is the lake
const MOST_PARTS: int = 260
const WIDTH: float = 5.0        ## metres of a fall with the width 1 in the card

var _shape: BenchShape
var _known: TrueHeights = TrueHeights.shared()


func _init(shape: BenchShape) -> void:
	super()
	_shape = shape
	for fall: Array in shape.card.each("falls"):
		var way: PackedVector3Array = _way_down(shape.card.spot(fall[0]))
		add_fall(way, float(fall[2]) * WIDTH, _slope_at(Vector2(way[-1].x, way[-1].z)).length() < LEVEL)
	finish()


func _way_down(from: Vector2) -> PackedVector3Array:
	var way := PackedVector3Array()
	var at: Vector2 = from
	var towards := Vector2.ZERO
	for part: int in MOST_PARTS:
		way.append(Vector3(at.x, _height(at), at.y))
		var slope: Vector2 = _slope_at(at)
		if slope.length() < LEVEL and part > 2:
			# A small hollow on the way is no lake: it runs over where the land around falls.
			slope = _slope_at(at, WIDE)
			if slope.length() < LEVEL:
				break
		# Water has weight: it does not turn round in every small hollow.
		towards = (slope.normalized() + towards * 0.6).normalized()
		at += towards * PART
	for pass_nr: int in 2:
		for i: int in range(1, way.size() - 1):
			var middle: Vector3 = (way[i - 1] + way[i] * 2.0 + way[i + 1]) * 0.25
			way[i] = Vector3(middle.x, _height(Vector2(middle.x, middle.z)), middle.z)
	return way


## Points downhill, as long as it is steep.
func _slope_at(at: Vector2, feel: float = FEEL) -> Vector2:
	return Vector2(_height(at - Vector2(feel, 0)) - _height(at + Vector2(feel, 0)), _height(at - Vector2(0, feel)) - _height(at + Vector2(0, feel))) / (2.0 * feel)


func _height(at: Vector2) -> float:
	var zero: Vector2 = _shape.card.middle
	var height: float = _known.height_at(zero.x + at.x, zero.y - at.y, 1) if _known else NAN
	if is_nan(height):
		height = _shape.land.smooth_height_at(zero.x + at.x, zero.y - at.y)
	return height - TrueShape.SEA_LEVEL_OF_ZERO
