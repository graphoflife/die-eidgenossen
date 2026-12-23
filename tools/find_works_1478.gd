extends Node
## Finds a free, dry and level place for every workshop of Lucerne 1478 near
## where it should be, and saves them to data/lucerne_1478_works.json. Open
## tools/find_works_1478.tscn and press F6 after the houses or streets changed.
## No source says where these places lay; only the kinds are plausible.

const OUTPUT: String = "res://data/lucerne_1478_works.json"
## Kind, wish, half size (right, front), allowed slope across it in metres,
## what lies in front (way, water), how far from the wish it may end up.
const WISHES: Array[Array] = [
	["warehouse", Vector2(-128, 186), Vector2(5.6, 5.2), 1.6, "way", 60.0],
	["bakehouse", Vector2(-110, -95), Vector2(4.4, 5.6), 1.6, "way", 70.0],
	["bakehouse", Vector2(-255, 195), Vector2(4.4, 5.6), 1.6, "way", 60.0],
	["dyers", Vector2(-290, 185), Vector2(5.2, 3.2), 1.6, "way", 60.0],
	["tanners", Vector2(60, -152), Vector2(5.6, 3.6), 1.8, "way", 70.0],
	["log_yard", Vector2(-352, -20), Vector2(5.4, 6.0), 2.4, "way", 70.0],
	["hostel", Vector2(-318, 372), Vector2(11.5, 9.0), 3.0, "way", 80.0],
	["hostel", Vector2(-478, 95), Vector2(11.5, 9.0), 3.0, "way", 80.0],
	["smithy", Vector2(-465, 70), Vector2(9.8, 6.0), 2.4, "way", 80.0],
	["smithy", Vector2(370, -432), Vector2(9.8, 6.0), 2.4, "way", 90.0],
	["wagon_maker", Vector2(-520, 85), Vector2(6.0, 6.6), 2.4, "way", 90.0],
	["rope_walk", Vector2(-205, 312), Vector2(2.6, 34.0), 5.0, "any", 90.0],
	["boat_builder", Vector2(30, 165), Vector2(6.6, 4.0), 2.0, "water", 90.0],
	["mason", Vector2(500, -355), Vector2(5.2, 5.8), 2.2, "way", 70.0],
	["lime_kiln", Vector2(-500, -140), Vector2(6.0, 6.8), 3.4, "way", 120.0],
	["brick_kiln", Vector2(-530, 62), Vector2(9.5, 7.0), 2.6, "way", 100.0],
	["wine_press", Vector2(-330, -88), Vector2(5.4, 5.4), 3.2, "way", 90.0],
	["cider_press", Vector2(-40, 318), Vector2(5.4, 5.4), 2.6, "way", 90.0],
	["bleaching", Vector2(-120, 268), Vector2(12.0, 9.0), 3.0, "any", 90.0],
	["herb_garden", Vector2(-240, 290), Vector2(6.4, 4.8), 2.4, "any", 40.0],
	["hospital_court", Vector2(-202, 270), Vector2(7.0, 4.8), 2.0, "any", 40.0],
	["inn_court", Vector2(-108, 210), Vector2(5.8, 3.6), 2.4, "any", 40.0],
	["fish_tanks", Vector2(58, -8), Vector2(0, 0), 0.0, "quay", 60.0],
	["hoist", Vector2(-135, 176), Vector2(0, 0), 0.0, "quay", 60.0],
]
const TURNS: int = 16
## Between two places, and from the lanes.
const APART: float = 2.5
const FROM_LANE: float = 0.9
## A workshop lies at most so far from its road, without water between.
const LONGEST_PATH: float = 24.0

var _shape: Lucerne1478Shape
var _taken: Array[PackedVector2Array] = []
var _walls: Array[PackedVector2Array] = []


func _ready() -> void:
	Plan1478.forget_works()
	TerrainShape.use(&"lucerne_1478")
	_shape = TerrainShape.shared() as Lucerne1478Shape
	_walls = [Plan1478.line("small_town_wall")]
	var musegg := PackedVector2Array([Vector2(-590, -99)])
	for tower: Array in Plan1478.PLAN.data.musegg:
		musegg.append(Vector2(tower[1], tower[2]))
	_walls.append(musegg)
	var found: Array[Array] = []
	for wish: Array in WISHES:
		var place: Array = _quay_near(wish[1], wish[5]) if wish[4] == "quay" else _find(wish)
		if place.is_empty():
			print("NO PLACE for %s near %s" % [wish[0], wish[1]])
			continue
		var at: Vector2 = place[0]
		found.append([wish[0], snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(place[1], 0.001), wish[2].x, wish[2].y] + ([snappedf(place[2].x, 0.1), snappedf(place[2].y, 0.1)] if place[2] != Vector2.INF else []))
		print("%-12s %s, %.0f m from the wish" % [wish[0], at, at.distance_to(wish[1])])
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	file.store_string(JSON.stringify({"source": "tools/find_works_1478.gd; every place is a guess", "works": found}, " ") + "\n")
	get_tree().quit()


func _find(wish: Array) -> Array:
	var half: Vector2 = wish[2]
	for ring: int in int(float(wish[5]) / 2.5):
		for step: int in maxi(ring * 5, 1):
			var at: Vector2 = wish[1] + Vector2.from_angle(step * TAU / maxi(ring * 5, 1)) * ring * 2.5
			if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF - 45.0 or _shape.building_distance(at.x, at.y) < minf(half.x, half.y) + 0.8:
				continue
			var road: Vector2 = _road_near(at)
			if wish[4] == "way" and road == Vector2.INF:
				continue
			var best: Array = []
			var nearest: float = INF
			for turn: int in TURNS:
				var facing: float = turn * TAU / TURNS
				var front: Vector2 = at + Vector2(sin(facing), cos(facing)) * (half.y + 4.0)
				var score: float = 0.0
				if wish[4] == "way":
					score = front.distance_to(road)
				elif wish[4] == "water":
					score = _shape.lake_distance(front.x, front.y)
				if score < nearest - 0.05 and _is_free(at, half, facing, wish[3]):
					nearest = score
					best = [at, facing, road]
			if not best.is_empty():
				_taken.append(LucernePlan.corners(at, half * 2.0 + Vector2.ONE * APART * 2.0, best[1]))
				return best
	return []


func _is_free(at: Vector2, half: Vector2, facing: float, slope: float) -> bool:
	var ground: PackedVector2Array = LucernePlan.corners(at, half * 2.0, facing)
	for other: PackedVector2Array in _taken:
		if not Geometry2D.intersect_polygons(ground, other).is_empty():
			return false
	var across := Vector2(cos(facing), -sin(facing))
	var out := Vector2(sin(facing), cos(facing))
	var low: float = INF
	var high: float = -INF
	var columns: int = ceili(half.x / 1.2)
	var rows: int = ceili(half.y / 1.2)
	for row: int in range(-rows, rows + 1):
		for column: int in range(-columns, columns + 1):
			var spot: Vector2 = at + across * half.x * column / columns + out * half.y * row / rows
			if _shape.building_distance(spot.x, spot.y) < 1.0 or _shape.lake_distance(spot.x, spot.y) < 2.2 or _shape.shores.river_at(spot.x, spot.y).x < 1.8 \
					or _shape.fields.crop_at(spot.x, spot.y) != FieldsPlan.Crop.NONE or _on_way(spot):
				return false
			low = minf(low, _shape.height_at(spot.x, spot.y))
			high = maxf(high, _shape.height_at(spot.x, spot.y))
	return high - low < slope


## The nearest point of a road one can walk to in a straight line.
func _road_near(at: Vector2) -> Vector2:
	var best := Vector2.INF
	var nearest: float = LONGEST_PATH
	for street: Array in Plan1478.streets() + Plan1478.streets(true):
		var line: PackedVector2Array = street[2]
		for i: int in line.size() - 1:
			var spot: Vector2 = Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
			if spot.distance_to(at) >= nearest:
				continue
			var free: bool = true
			for step: int in 13:
				var on: Vector2 = at.lerp(spot, step / 12.0)
				free = free and _shape.building_distance(on.x, on.y) > 0.8 and _shape.shores.river_at(on.x, on.y).x > 1.0 and _shape.lake_distance(on.x, on.y) > 1.0
			if free:
				nearest = spot.distance_to(at)
				best = spot
	return best


## Streets, squares, bridges and the walls stay free.
func _on_way(spot: Vector2) -> bool:
	for street: Array in Plan1478.streets() + Plan1478.streets(true):
		if _is_near(spot, street[2], float(street[1]) + FROM_LANE):
			return true
	for square: Vector3 in Plan1478.squares():
		if spot.distance_to(Vector2(square.x, square.y)) < square.z:
			return true
	for wall: PackedVector2Array in _walls:
		if _is_near(spot, wall, 6.0):
			return true
	for bridge: String in Plan1478.PLAN.data.bridges:
		if _is_near(spot, Plan1478.bridge(bridge), 4.5):
			return true
	return false


func _is_near(spot: Vector2, line: PackedVector2Array, room: float) -> bool:
	for i: int in line.size() - 1:
		if spot.distance_squared_to(Geometry2D.get_closest_point_to_segment(spot, line[i], line[i + 1])) < room * room:
			return true
	return false


## The nearest point of the quay without a bridge or a house; looks at the water.
func _quay_near(wish: Vector2, far: float) -> Array:
	var best: Array = []
	var nearest: float = far
	for bank: String in ["left_bank", "right_bank"]:
		for at: Vector2 in GradedWay.even_steps(Plan1478.line(bank), 2.0):
			if at.distance_to(wish) > nearest or _shape.building_distance(at.x, at.y) < 3.0:
				continue
			if Plan1478.PLAN.data.bridges.keys().any(func(called: String) -> bool: return _is_near(at, Plan1478.bridge(called), 7.0)):
				continue
			var out := Vector2.ZERO
			for k: int in 16:
				var way: Vector2 = Vector2.from_angle(k * TAU / 16.0)
				if _shape.lake_distance(at.x + way.x * 3.0, at.y + way.y * 3.0) < _shape.lake_distance(at.x + out.x * 3.0, at.y + out.y * 3.0):
					out = way
			nearest = at.distance_to(wish)
			best = [at, atan2(out.x, out.y), Vector2.INF]
	return best
