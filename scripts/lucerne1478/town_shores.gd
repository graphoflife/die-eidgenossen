class_name TownShores
extends DrawnShores
## Lake and Reuss at Lucerne as they were about 1478: the banks of the plan, the
## ditches, and the brook of Kriens in its bed of stone. Level 0 everywhere.

const SHALLOWS: float = 0.035         ## fall of the flat, marshy shore below the Hof bridge
const RIVER_DEEP: float = 2.9
const BROOK_DEEP: float = 0.55


func _init(land: SwissLand, zero: Vector2) -> void:
	super(land, zero)
	_water = Plan1478.line("right_bank")
	_note(_water, 0.0)
	var left: PackedVector2Array = Plan1478.line("left_bank")
	_note(left, 0.0)
	_water.append_array([Vector2(-1500, -165), Vector2(-1500, -118)])
	_water.append_array(left)
	_water.append_array([Vector2(1500, 330), Vector2(1500, -330)])
	for ditch: Array in Plan1478.PLAN.data.ditches:
		_note(Plan1478.points(ditch[1]), ditch[0])
	_sort_pieces()


## Follows the brook down to the Reuss; needs the land, so the shape calls it.
func add_brook(ground: Callable, zero: Vector2) -> void:
	var bed: Array = Plan1478.PLAN.data.brook
	var course: PackedVector2Array = GradedWay.even_steps(Plan1478.points(bed[1]), 8.0)
	var data: Dictionary = {name = "Krienbach", width = float(bed[0]) * 2.0, depth = BROOK_DEEP, points = []}
	var level: float = 1000.0
	for i: int in course.size():
		var last: float = float(course.size() - 1 - i) * 8.0
		level = minf(level, maxf(minf(ground.call(course[i].x, course[i].y) - 1.0, 0.05 + last * 0.022), 0.05))
		data.points.append([zero.x + course[i].x, zero.y - course[i].y, level + TrueShape.SEA_LEVEL_OF_ZERO])
	_sort_in(Rivers.new(data), zero)


## How fast the bed falls and how deep it gets: x, y.
func bed_at(x: float, z: float) -> Vector2:
	var lake: float = smoothstep(60.0, 220.0, x + z * 0.25)
	var bed := Vector2(lerpf(0.45, 0.14, lake), lerpf(RIVER_DEEP, 16.0, lake))
	# Reeds and mud between the Hof bridge and the shore.
	if x > 70.0 and z < -62.0:
		bed = Vector2(lerpf(bed.x, SHALLOWS, smoothstep(70.0, 100.0, x) * smoothstep(-62.0, -90.0, z)), bed.y)
	return bed


## For the look of the water: direction (red, green), how much it is lake (blue),
## white water (alpha), as in lake_water.gd.
func flow_at(at: Vector2) -> Color:
	var white: float = 0.0
	if at.x < -230.0 and at.x > -470.0:
		var weir: PackedVector2Array = Plan1478.line("weir")
		for i: int in weir.size() - 1:
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, weir[i], weir[i + 1])
			white = maxf(white, 1.0 - smoothstep(1.0, 11.0, at.distance_to(near)))
	return Color(0.0, 0.5, smoothstep(-90.0, 60.0, at.x), maxf(lerpf(0.16, 0.10, smoothstep(-300.0, -150.0, at.x)), white * 0.75))
