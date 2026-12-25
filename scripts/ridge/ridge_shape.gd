class_name RidgeShape
extends TrueShape
## The ridge above Stoos from the Klingenstock to the Fronalpstock, today. One
## square of 3 km holds the whole way, so nothing changes while one walks.

const MIDDLE := Vector2(692650, 201950)
## Along the crest of the measured heights, from the Klingenstock (first) to
## the Fronalpstock (last). Found by rule: high ground is cheap, steep is dear.
const PATH: PackedVector2Array = [Vector2(1430, 500), Vector2(1390, 510), Vector2(1357, 523), Vector2(1323, 537), Vector2(1289, 551), Vector2(1253, 567), Vector2(1219, 581), Vector2(1185, 595),
	Vector2(1150, 600), Vector2(1119, 599), Vector2(1089, 589), Vector2(1050, 570), Vector2(1010, 550), Vector2(975, 535), Vector2(940, 530), Vector2(902, 538),
	Vector2(874, 546), Vector2(835, 555), Vector2(801, 569), Vector2(771, 579), Vector2(740, 580), Vector2(710, 580), Vector2(680, 580), Vector2(650, 580),
	Vector2(620, 580), Vector2(589, 579), Vector2(559, 569), Vector2(520, 550), Vector2(485, 535), Vector2(457, 527), Vector2(420, 520), Vector2(390, 520),
	Vector2(350, 510), Vector2(320, 500), Vector2(289, 489), Vector2(250, 470), Vector2(213, 450), Vector2(180, 430), Vector2(148, 410), Vector2(121, 390),
	Vector2(99, 370), Vector2(73, 350), Vector2(49, 330), Vector2(20, 310), Vector2(-9, 290), Vector2(-31, 270), Vector2(-57, 250), Vector2(-80, 230),
	Vector2(-100, 210), Vector2(-120, 190), Vector2(-140, 166), Vector2(-160, 138), Vector2(-180, 111), Vector2(-200, 90), Vector2(-221, 70), Vector2(-247, 50),
	Vector2(-274, 30), Vector2(-305, 15), Vector2(-340, 10), Vector2(-371, 11), Vector2(-400, 20), Vector2(-428, 29), Vector2(-463, 25), Vector2(-492, 10),
	Vector2(-514, -16), Vector2(-549, -29), Vector2(-580, -30), Vector2(-610, -30), Vector2(-640, -30), Vector2(-670, -30), Vector2(-700, -30), Vector2(-730, -30),
	Vector2(-761, -29), Vector2(-791, -19), Vector2(-830, 0), Vector2(-869, 10), Vector2(-894, -7), Vector2(-905, -37), Vector2(-931, -60), Vector2(-958, -80),
	Vector2(-987, -100), Vector2(-1013, -120), Vector2(-1039, -134), Vector2(-1074, -137), Vector2(-1104, -120), Vector2(-1140, -109), Vector2(-1179, -120), Vector2(-1209, -141),
	Vector2(-1230, -168), Vector2(-1250, -196), Vector2(-1270, -220), Vector2(-1293, -240), Vector2(-1319, -260), Vector2(-1340, -280), Vector2(-1360, -300), Vector2(-1380, -321),
	Vector2(-1400, -348), Vector2(-1419, -380), Vector2(-1429, -409), Vector2(-1430, -440), Vector2(-1430, -470), Vector2(-1430, -500), Vector2(-1424, -537), Vector2(-1427, -577),
	Vector2(-1430, -610), Vector2(-1430, -640), Vector2(-1430, -650)]
const PATH_HALF: float = 0.85
## Half width of the bare ground.
const TREAD: float = -0.18
## Nobody dug a road up here: the path keeps to the ground, metres.
const DIG: float = 0.75
## Share of the bare earth that a dug path shows; grass has grown over the rest.
const FRESH: float = 0.30
## Level ground for houses: x, z, radius. Where they stand is guessed.
const LIFT_EAST := Vector2(1376, 468)
const HUT := Vector2(-962, -128)
const INN := Vector2(-1398, -742)
const YARDS: Array[Vector4] = [Vector4(1376, 468, 7, 0), Vector4(-962, -128, 8, 0), Vector4(-1398, -742, 15, 0)]


func _prepare() -> void:
	zero = MIDDLE
	lookout = PATH[-1]
	ways_are_built = false
	# Mown and grazed steep grass up to the crest.
	turf_holds = 0.12
	super()


## The crest is open pasture; spruces come up from the north side.
func forest_at(x: float, z: float, height: float) -> float:
	return wood_at(x, z, height)


func lone_tree_chance(x: float, z: float) -> float:
	return 0.002 if sea_height(height_at(x, z)) < 1650.0 else 0.0


func outer_forest_at(x: float, z: float) -> bool:
	return wood_at(x, z, compute_height(x, z)) > 0.5


## Limestone of the Helvetic nappes.
func lime_at(_x: float, _z: float) -> float:
	return 0.9


func building_distance(x: float, z: float) -> float:
	var nearest: float = 1000.0
	for yard: Vector4 in YARDS:
		nearest = minf(nearest, maxf(Vector2(x - yard.x, z - yard.y).length() - yard.z, 0.0))
	return nearest


func _shape_land() -> void:
	for yard: Vector4 in YARDS:
		_level(Vector2(yard.x, yard.y), yard.z)
	var way := GradedWay.new(PATH, GradedWay.Kind.FOOT, PATH_HALF)
	way.dig = DIG
	WayGrader.new(self).grade(way)
	_heal(way)
	way.tread = TREAD
	ways.append(way)
	trails.trail = way.line
	trails.trail_heights = way.heights


## Lets grass grow back over what the grader has cut.
func _heal(way: GradedWay) -> void:
	const AROUND: int = 7
	var done: Dictionary[int, bool] = {}
	for spot: Vector2 in way.line:
		var middle := Vector2i((spot + Vector2(HALF, HALF)).round())
		for z: int in range(maxi(middle.y - AROUND, 0), mini(middle.y + AROUND, RES - 1) + 1):
			for x: int in range(maxi(middle.x - AROUND, 0), mini(middle.x + AROUND, RES - 1) + 1):
				var i: int = z * RES + x
				if not done.has(i):
					done[i] = true
					banks[i] = int(banks[i] * FRESH)


## A flat yard at the height of its middle; its rim runs out softly.
func _level(middle: Vector2, radius: float) -> void:
	var rim: float = radius * 1.6
	var level: float = height_at(middle.x, middle.y)
	for z: int in range(floori(middle.y - rim), ceili(middle.y + rim) + 1):
		for x: int in range(floori(middle.x - rim), ceili(middle.x + rim) + 1):
			var i: int = int(z + HALF) * RES + int(x + HALF)
			heights[i] = lerpf(level, heights[i], smoothstep(radius, rim, middle.distance_to(Vector2(x, z))))


## The places along the way, for the F1 list.
func places() -> Dictionary:
	return {"Klingenstock": PATH[0], "Huser Stock": Vector2(-440, 30), "Furggeli": Vector2(-970, -90), "Fronalpstock": PATH[-1]}
