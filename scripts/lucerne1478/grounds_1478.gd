extends "res://scripts/lucerne/grounds.gd"
## Vines and orchards below the Musegg, gardens behind the houses, farms along
## the roads, the harbour. By rule, because no plan of them is known; Martini's
## view of 1597 shows vines and trees in these places.

@export var vine_gap: float = 1.9
@export var vineyards: int = 5
@export var garden_step: float = 7.5
@export var landing_boats: int = 5

var _dice := RandomNumberGenerator.new()


func _init() -> void:
	detail_reach = 52.0
	shadow_reach = 44.0


func _plan() -> void:
	_dice.seed = 1597
	for farm: Array in Plan1478.farms():
		at(farm[1], FarmBuildings.draw.bind(farm))
	Workshops1478.plan(_shape, at)
	_plan_vines()
	_plan_orchards()
	_plan_back_gardens()
	_plan_graves()
	_plan_boats()
	_plan_drain()


## The course of the Musegg wall: height of the slope in z at a given x.
func _wall_z(x: float) -> float:
	var towers: Array = Plan1478.PLAN.data.musegg
	for i: int in towers.size() - 1:
		if x < float(towers[i + 1][1]):
			return remap(maxf(x, towers[0][1]), towers[i][1], towers[i + 1][1], towers[i][2], towers[i + 1][2])
	return towers[-1][2]


func _is_free(spot: Vector2, walls: float = 3.0, lane: float = 1.6) -> bool:
	var land := _shape as Lucerne1478Shape
	return maxf(absf(spot.x), absf(spot.y)) < TerrainShape.HALF - 16.0 and land.building_distance(spot.x, spot.y) > walls and land.trodden_distance(spot.x, spot.y) > lane \
			and land.lake_distance(spot.x, spot.y) > 3.0 and land.shores.river_at(spot.x, spot.y).x > 2.0 and land.fields.crop_at(spot.x, spot.y) == FieldsPlan.Crop.NONE


## Rows straight down the slope that looks south.
func _plan_vines() -> void:
	for yard: int in vineyards:
		var left: float = -520.0 + yard * 74.0
		var right: float = left + _dice.randf_range(48.0, 62.0)
		var x: float = left
		while x < right:
			var from := Vector2(x, _wall_z(x) + 13.0)
			var to := Vector2(x + 2.0, from.y + 30.0 + 5.0 * sin(x * 0.05))
			if _is_free(from) and _is_free(to) and _is_free(from.lerp(to, 0.5)):
				at((from + to) * 0.5, YardParts.vine_row.bind(from, to))
			x += vine_gap


## Fruit trees in loose rows: inside the Musegg, and on the meadows around the town.
func _plan_orchards() -> void:
	const ROWS: Array[Rect2] = [Rect2(-420, -120, 250, 60), Rect2(-130, -230, 150, 90), Rect2(-60, -330, 190, 70), Rect2(130, -330, 90, 70), Rect2(-560, -90, 90, 60),
		Rect2(-90, 290, 150, 90), Rect2(-250, 372, 130, 70), Rect2(-560, 130, 90, 90), Rect2(-470, 330, 90, 80), Rect2(290, -480, 110, 60), Rect2(20, 230, 90, 60)]
	for area: Rect2 in ROWS:
		var turn: float = _dice.randf_range(-0.2, 0.2)
		for row: int in int(area.size.y / 8.5):
			for column: int in int(area.size.x / 8.0):
				var spot: Vector2 = area.position + Vector2(column * 8.0 + _dice.randf_range(-1.4, 1.4), row * 8.5 + _dice.randf_range(-1.2, 1.2))
				spot = area.get_center() + (spot - area.get_center()).rotated(turn)
				if _dice.randf() > 0.2 and _is_free(spot, 5.0, 2.6):
					trees.add([&"apple", &"apple", &"pear", &"cherry"][_dice.randi() % 4], _shape.on_ground(spot), 0.6 if _dice.randf() < 0.15 else _dice.randf_range(0.8, 1.05))


## Cabbages, herbs, wood and a tree in the yards between the rows of houses.
func _plan_back_gardens() -> void:
	var land := _shape as Lucerne1478Shape
	for row: int in range(int(-205.0 / garden_step), int(330.0 / garden_step)):
		for column: int in range(int(-455.0 / garden_step), int(125.0 / garden_step)):
			var spot: Vector2 = Vector2(column + _dice.randf_range(0.2, 0.8), row + _dice.randf_range(0.2, 0.8)) * garden_step
			if land.town_distance(spot.x, spot.y) > 0.5 or not _is_free(spot, 3.4, 0.7) or land.lake_distance(spot.x, spot.y) < 7.0 or _near_square(spot):
				continue
			var turn: float = _dice.randf_range(-0.3, 0.3)
			var along := Vector2.from_angle(turn) * 2.3
			match _dice.randi() % 7:
				0, 1:
					trees.add([&"apple", &"pear", &"cherry", &"lime"][_dice.randi() % 4], _shape.on_ground(spot), _dice.randf_range(0.6, 0.9))
				2, 3, 4:
					for k: int in 3:
						var side: Vector2 = along.normalized().orthogonal() * (k - 1) * 1.75
						var kind: int = _dice.randi() % 4
						if _is_soil(spot + side - along) and _is_soil(spot + side) and _is_soil(spot + side + along):
							at(spot, YardParts.bed.bind(spot + side - along, spot + side + along, 1.1, kind))
				5:
					at(spot, YardParts.timber_stack.bind(spot, turn, _dice.randf_range(2.6, 3.8)))
				_:
					trees.add(&"bush", _shape.on_ground(spot), _dice.randf_range(0.7, 1.1))


## Nobody digs up a street or a paved yard.
func _is_soil(spot: Vector2) -> bool:
	return _shape.trodden_distance(spot.x, spot.y) > 0.9


func _near_square(spot: Vector2) -> bool:
	for square: Vector3 in Plan1478.squares():
		if spot.distance_to(Vector2(square.x, square.y)) < square.z + 3.0:
			return true
	return false


## The dead lie on the south side of the great church; limes in the court.
func _plan_graves() -> void:
	var church: Vector2 = Plan1478.site("hofkirche")
	for row: int in 5:
		for i: int in 22:
			var spot: Vector2 = church + Vector2(-20.0 + i * 1.9 + _dice.randf_range(-0.2, 0.2), 14.0 + row * 3.0)
			if _dice.randf() < 0.72 and _is_free(spot, 1.6, 0.8):
				at(spot, YardParts.grave_cross.bind(spot, _dice.randf_range(-0.1, 0.1)))
	var court: Vector2 = Plan1478.square("Hof")
	for k: int in 5:
		var spot: Vector2 = court + Vector2.from_angle(k * TAU / 5.0 + 0.4) * 10.0
		trees.add(&"lime", _shape.on_ground(spot), 0.95)


## Boats tied up where the lake meets the town, away from the bridges.
func _plan_boats() -> void:
	var land := _shape as Lucerne1478Shape
	var moored: int = 0
	for bank: String in ["left_bank", "right_bank"]:
		for spot: Vector2 in GradedWay.even_steps(Plan1478.line(bank), 9.0):
			if spot.x < -190.0 or spot.x > 116.0 or spot.y > 215.0 or land.town_distance(spot.x, spot.y) > 6.0 or _dice.randf() < 0.45 or moored > landing_boats * 4:
				continue
			var out := Vector2.ZERO
			for k: int in 12:
				var way: Vector2 = Vector2.from_angle(k * TAU / 12.0)
				if land.lake_distance(spot.x + way.x * 2.4, spot.y + way.y * 2.4) < land.lake_distance(spot.x + out.x * 2.4, spot.y + out.y * 2.4):
					out = way
			var place: Vector2 = spot + out * 1.7
			if land.lake_distance(place.x, place.y) > -1.2 or _near_bridge(place):
				continue
			moored += 1
			at(place, _boat.bind(place, atan2(out.y, -out.x) + (0.0 if _dice.randf() < 0.8 else PI), _dice.randf() < 0.3))


## The covered drain below the front mill lane: slabs of sandstone, some of them worn.
func _plan_drain() -> void:
	var steps: PackedVector2Array = GradedWay.even_steps(GradedWay.round_off(Plan1478.street("Vordere Muehlengasse")), 1.15)
	for first: int in range(8, steps.size() - 10, 12):
		var part: PackedVector2Array = steps.slice(first, first + 13)
		at(part[mini(6, part.size() - 1)], _slabs.bind(part))


func _slabs(site: SiteSketch, part: PackedVector2Array) -> void:
	for i: int in part.size() - 1:
		var way: Vector2 = part[i + 1] - part[i]
		var middle: Vector2 = (part[i] + part[i + 1]) * 0.5 + way.normalized().orthogonal() * 0.35
		var turn := Basis(Vector3.UP, atan2(way.x, way.y) + site.rng.randf_range(-0.03, 0.03))
		site.block(_shape.on_ground(middle, site.rng.randf_range(0.015, 0.03)), Vector3(0.6, 0.06, way.length() - 0.03), site.shade(Color(0.33, 0.29, 0.24, 1.0), 0.14), turn)


func _near_bridge(at_place: Vector2) -> bool:
	for bridge: String in ["kapellbruecke", "reussbruecke", "spreuerbruecke", "hofbruecke"]:
		var line: PackedVector2Array = Plan1478.bridge(bridge)
		for i: int in line.size() - 1:
			if at_place.distance_to(Geometry2D.get_closest_point_to_segment(at_place, line[i], line[i + 1])) < 5.5:
				return true
	return false


func _boat(site: SiteSketch, place: Vector2, turn: float, barge: bool) -> void:
	var spot := Vector3(place.x, 0.15, place.y)
	var facing := Basis(Vector3.UP, turn)
	var size: Vector3 = Vector3(1.9, 0.8, 7.6) if barge else Vector3(1.3, 0.52, 4.4)
	BoatShape.draw(site.base, spot - site.origin, facing, size, site.rng)
	site.solid(spot, Vector3(size.x - 0.1, 0.9, size.z - 0.3), facing)
	if barge:
		StreetProps.barrel(site.near, site.local(Transform3D(facing, spot + facing * Vector3(0, 0.02, -1.3))), site.rng)
		StreetProps.sacks(site.near, site.local(Transform3D(facing, spot + facing * Vector3(0, 0.02, 0.7))), site.rng)
	else:
		StreetProps.basket(site.near, site.local(Transform3D(facing, spot + facing * Vector3(0, 0.03, 0.9))), site.rng)
