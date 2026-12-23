class_name GroundsPlan
extends RefCounted
## What lies around the houses of Lucerne: the river front, the churchyard,
## gardens inside the walls. Only data; town_ground.gd shapes the land for it
## and the scripts beside this one draw it. x = east, y = south.

enum Edge { STONE, TIMBER, STEPS, SLIP }
enum Use { BEDS, ORCHARD, VINES, HAY, GOATS, POULTRY, WOOD, GRAVES, BLEACH, POND, HERBS }

## River front from west to east: a point near the end of each stretch and what
## holds the bank there. A slip is open gravel where boats are pulled ashore.
const NORTH_FRONT: Array[Array] = [
	[Vector2(-287, -34), Edge.TIMBER], [Vector2(-281, -33), Edge.STEPS], [Vector2(-262, -32), Edge.TIMBER], [Vector2(-240, -34), Edge.TIMBER], [Vector2(-217, -35), Edge.STONE], [Vector2(-211, -35), Edge.STEPS],
	[Vector2(-184, -37), Edge.STONE], [Vector2(-160, -38), Edge.TIMBER], [Vector2(-149, -39), Edge.SLIP], [Vector2(-128, -40), Edge.STONE], [Vector2(-121, -40), Edge.STEPS],
	[Vector2(-96, -43), Edge.STONE], [Vector2(-76, -45), Edge.TIMBER], [Vector2(-70, -46), Edge.STEPS], [Vector2(-43, -51), Edge.TIMBER], [Vector2(-31, -53), Edge.SLIP],
	[Vector2(9, -60), Edge.STONE], [Vector2(15, -61), Edge.STEPS], [Vector2(38, -63), Edge.STONE], [Vector2(62, -65), Edge.TIMBER], [Vector2(84, -73), Edge.STONE],
	[Vector2(88, -81), Edge.STEPS], [Vector2(101, -104), Edge.STONE],
]
const SOUTH_FRONT: Array[Array] = [
	[Vector2(-262, 19), Edge.STONE], [Vector2(-236, 20), Edge.TIMBER], [Vector2(-207, 21), Edge.STONE], [Vector2(-201, 21), Edge.STEPS], [Vector2(-178, 22), Edge.TIMBER],
	[Vector2(-163, 22), Edge.SLIP], [Vector2(-128, 24), Edge.STONE], [Vector2(-122, 25), Edge.STEPS], [Vector2(-96, 31), Edge.STONE], [Vector2(-90, 33), Edge.STEPS], [Vector2(-64, 41), Edge.STONE],
	[Vector2(-50, 45), Edge.SLIP], [Vector2(-26, 53), Edge.TIMBER], [Vector2(-20, 55), Edge.STEPS], [Vector2(12, 63), Edge.STONE], [Vector2(26, 65), Edge.SLIP],
	[Vector2(40, 66), Edge.TIMBER], [Vector2(53, 67), Edge.STONE], [Vector2(59, 67.6), Edge.STEPS], [Vector2(66.6, 68), Edge.TIMBER], [Vector2(70.4, 68), Edge.STEPS], [Vector2(83, 70), Edge.TIMBER],
]
## The working lane along the river: on the south bank?, from, to. Where houses
## stand in the water the way goes round them by the street.
const RIVER_LANES: Array[Array] = [[false, Vector2(-297, -40), Vector2(77, -64.5)], [true, Vector2(-273, 16), Vector2(-116, 25)], [true, Vector2(-95, 31), Vector2(-86, 33)], [true, Vector2(-61, 39), Vector2(-45, 44)], [true, Vector2(-22, 50), Vector2(83, 65)]]
const RIVER_LANE_AWAY: float = 2.35   ## its middle from the edge of the water
const RIVER_LANE_HALF: float = 1.25
## No barges or goods here: x, z, radius.
const KEEP_CLEAR: Array[Vector3] = [Vector3(65, 64, 7.5), Vector3(52, 62, 5.0), Vector3(76, 64, 6.0)]
## Where the two fronts begin.
const NORTH_FROM := Vector2(-300, -35)
const SOUTH_FROM := Vector2(-277, 19)

## The level churchyard on the hill, cut into the slope above and walled up below.
static var CHURCHYARD: PackedVector2Array = PackedVector2Array([Vector2(225, -176), Vector2(240, -172.5), Vector2(262, -171), Vector2(281, -174), Vector2(287, -191), Vector2(283, -209), Vector2(258, -213), Vector2(234, -211), Vector2(224, -201), Vector2(223, -187)])
const CHURCHYARD_LEVEL: float = 16.6

## The wall down to the water at the ends of both quarters. A gap between two
## lines is a small water gate.
static var LAKE_WALLS: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(88, -100), Vector2(86.5, -92), Vector2(84.8, -84.5)]), PackedVector2Array([Vector2(83.6, -81.5), Vector2(80, -75), Vector2(77.5, -70.5)]),
	PackedVector2Array([Vector2(78, 98), Vector2(83, 88), Vector2(86, 77)]),
	PackedVector2Array([Vector2(-276, 28), Vector2(-277, 20)]), PackedVector2Array([Vector2(-300, -41), Vector2(-299.5, -34.5)]),
]
## Round towers at the water: x, z, radius, height.
const SHORE_TOWERS: Array[Vector4] = [Vector4(78, -70, 3.0, 9.5), Vector4(86.5, 74, 3.1, 10.0)]
## Rows of piles in the lake, with an opening for boats between them.
static var STOCKADES: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(90, 70), Vector2(99, 55), Vector2(104, 36), Vector2(105, 20)]),
	PackedVector2Array([Vector2(104, 5), Vector2(101, -18), Vector2(95, -42), Vector2(83, -63)]),
]

## Foot paths between the gardens: half width, course.
const LANES: Array[Array] = [
	# Along the inside of the north wall.
	[1.7, [Vector2(-296.5, -56), Vector2(-298.5, -84), Vector2(-299.5, -112), Vector2(-291, -140), Vector2(-275, -187), Vector2(-240, -202.5), Vector2(-189, -219.5), Vector2(-136, -222), Vector2(-80, -223.5), Vector2(-30, -217.5), Vector2(16, -211.5), Vector2(68, -177), Vector2(80, -140), Vector2(82, -122), Vector2(76, -113)]],
	# Behind the last row of houses.
	[1.6, [Vector2(-300, -118), Vector2(-284, -134), Vector2(-262, -141.5), Vector2(-180, -149.5), Vector2(-108, -159), Vector2(-90, -161.5), Vector2(-30, -165.5), Vector2(20, -168), Vector2(58, -166), Vector2(76, -154)]],
	# Halfway up between the gardens.
	[1.5, [Vector2(-280, -172), Vector2(-240, -178), Vector2(-160, -187), Vector2(-109, -190), Vector2(-80, -191), Vector2(-31, -190), Vector2(10, -188), Vector2(46, -180), Vector2(69, -174)]],
	# Up and down, with steps.
	[1.5, [Vector2(-216, -147), Vector2(-213, -166), Vector2(-216, -182), Vector2(-212, -198), Vector2(-213, -212)]],
	[1.5, [Vector2(-108, -199), Vector2(-109.5, -210), Vector2(-107, -222)]],
	[1.5, [Vector2(-31, -166), Vector2(-28, -178), Vector2(-32, -191), Vector2(-29.5, -204), Vector2(-32, -217)]],
	# Along the inside of the south wall.
	[1.7, [Vector2(-268, 36), Vector2(-265.5, 62), Vector2(-244, 94.5), Vector2(-200, 109.5), Vector2(-172, 118.5), Vector2(-120, 122.5), Vector2(-60, 124.5), Vector2(-20, 127.5), Vector2(10, 128.8), Vector2(38, 126), Vector2(56, 119.5), Vector2(68, 113), Vector2(73, 97), Vector2(72, 90)]],
]
## Gardens on the slope below the north wall. Each row lies between two lanes:
## from x, to x, number of terraces, use.
const LOWER_ROW: Array[Array] = [
	[-272.0, -254.0, 3, Use.HAY], [-254.0, -236.0, 3, Use.BEDS], [-236.0, -218.0, 4, Use.ORCHARD], [-211.0, -191.0, 4, Use.BEDS], [-191.0, -170.0, 4, Use.BLEACH],
	[-170.0, -150.0, 4, Use.ORCHARD], [-150.0, -131.0, 4, Use.HERBS], [-131.0, -112.0, 4, Use.BEDS], [-106.0, -88.0, 4, Use.ORCHARD], [-88.0, -70.0, 3, Use.BEDS],
	[-70.0, -51.0, 3, Use.POULTRY], [-51.0, -34.0, 3, Use.BEDS], [-26.0, -8.0, 3, Use.ORCHARD], [-8.0, 11.0, 3, Use.BEDS], [11.0, 28.0, 2, Use.HERBS], [28.0, 46.0, 2, Use.ORCHARD],
]
const UPPER_ROW: Array[Array] = [
	[-262.0, -238.0, 3, Use.GOATS], [-238.0, -217.0, 4, Use.ORCHARD], [-210.0, -187.0, 5, Use.VINES], [-187.0, -160.0, 5, Use.VINES], [-160.0, -138.0, 4, Use.HAY],
	[-138.0, -113.0, 5, Use.VINES], [-104.0, -80.0, 5, Use.VINES], [-80.0, -58.0, 4, Use.GOATS], [-58.0, -35.0, 5, Use.VINES], [-28.0, -8.0, 4, Use.HAY],
	[-8.0, 14.0, 3, Use.ORCHARD], [14.0, 36.0, 3, Use.GOATS], [36.0, 56.0, 2, Use.BEDS],
]
## Yards on level ground: four corners around the edge (the gate is in the
## first side), use.
const YARDS: Array[Array] = [
	[[Vector2(-251, 86.5), Vector2(-229, 87), Vector2(-229, 97.5), Vector2(-245, 91.5)], Use.POULTRY],
	[[Vector2(-226, 87), Vector2(-207, 87), Vector2(-206.5, 105), Vector2(-225.5, 98.5)], Use.BEDS],
	[[Vector2(-204, 87), Vector2(-187, 87.5), Vector2(-187.5, 111), Vector2(-203.5, 106)], Use.ORCHARD],
	[[Vector2(-153.5, 93), Vector2(-139, 93), Vector2(-139, 118), Vector2(-153, 117)], Use.WOOD],
	[[Vector2(-136, 93), Vector2(-121, 93), Vector2(-121, 119.5), Vector2(-136, 118.5)], Use.BEDS],
	[[Vector2(-91.5, 98), Vector2(-71, 98), Vector2(-70.5, 121), Vector2(-91.5, 119.5)], Use.GRAVES],
	[[Vector2(-66.5, 106), Vector2(-45, 107), Vector2(-44, 122), Vector2(-66.5, 121.5)], Use.HERBS],
	[[Vector2(-41, 113), Vector2(-24, 118), Vector2(-23, 124.5), Vector2(-41, 123)], Use.BEDS],
	[[Vector2(-296, -128), Vector2(-275, -140), Vector2(-277, -165), Vector2(-287, -140)], Use.POND],
]
## Metres to bare ground, for the grass: 0 = trodden, 5 = thick grass.
const YARD_BARE: Dictionary = {Use.BEDS: 0.9, Use.ORCHARD: 4.6, Use.VINES: 1.35, Use.HAY: 6.0, Use.GOATS: 1.15, Use.POULTRY: 0.75, Use.WOOD: 0.3, Use.GRAVES: 1.6, Use.BLEACH: 5.0, Use.POND: 1.1, Use.HERBS: 0.95}


## Corners of a garden in one of the two rows, first side below.
static func row_corners(upper: bool, garden: Array) -> PackedVector2Array:
	var low: PackedVector2Array = lane(2 if upper else 1)
	var high: PackedVector2Array = lane(0 if upper else 2)
	var a: float = garden[0]
	var b: float = garden[1]
	return [Vector2(a, line_z(low, a) - 1.8), Vector2(b, line_z(low, b) - 1.8), Vector2(b, line_z(high, b) + 1.8), Vector2(a, line_z(high, a) + 1.8)]


static func lane(number: int) -> PackedVector2Array:
	return PackedVector2Array(LANES[number][1])


## z of a line that runs from west to east.
static func line_z(line: PackedVector2Array, x: float) -> float:
	for i: int in line.size() - 1:
		if x >= line[i].x and x <= line[i + 1].x:
			return lerpf(line[i].y, line[i + 1].y, (x - line[i].x) / maxf(line[i + 1].x - line[i].x, 0.01))
	return line[0].y if x < line[0].x else line[-1].y


## How high the edge of the bank stands above the water.
static func quay_top(x: float, z: float) -> float:
	return 1.62 + 0.13 * sin(x * 0.083 + z * 0.05) + 0.09 * sin(x * 0.031 + 1.7)


## Metres to the edge of an area, negative inside.
static func edge_distance(at: Vector2, area: PackedVector2Array) -> float:
	var nearest: float = INF
	for i: int in area.size():
		nearest = minf(nearest, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, area[i], area[(i + 1) % area.size()])))
	return -sqrt(nearest) if Geometry2D.is_point_in_polygon(at, area) else sqrt(nearest)
