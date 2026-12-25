extends "res://scripts/lucerne/market.gd"
## Stalls, fountains and landing stages of 1478. Corn, wine and fish had their
## own markets. The big fountain of the Wine Market came only in 1481.


## Room a thing takes from its middle.
const STALL: float = 1.7
const CART: float = 1.0
## What stays free beside the middle of a street: share of its half width, and a shoulder.
const FREE_SHARE: float = 0.55
const SHOULDER: float = 0.36


func _init() -> void:
	var corn: Vector2 = Plan1478.square("Kornmarkt")
	var wine: Vector2 = Plan1478.square("Weinmarkt")
	var chapel: Vector2 = Plan1478.square("Kapellplatz")
	var friars: Vector2 = Plan1478.square("Barfuesserplatz")
	var fish: Vector2 = Plan1478.square("Fischmarkt")
	stalls = []
	for at: Vector3 in [Vector3(-6, -5, 40), Vector3(-1.5, -8, 5), Vector3(5, -7, -25), Vector3(-7.5, 3, 100), Vector3(7, 5, -110)]:
		stalls.append(Vector3(corn.x + at.x, corn.y + at.y, at.z))
	for at: Vector3 in [Vector3(-5, -6, 30), Vector3(4, -7, -20)]:
		stalls.append(Vector3(wine.x + at.x, wine.y + at.y, at.z))
	for at: Vector3 in [Vector3(-3, -3.5, 10), Vector3(3, -3, -20)]:
		stalls.append(Vector3(fish.x + at.x, fish.y + at.y, at.z))
	stalls.append(Vector3(chapel.x - 4, chapel.y - 8, 15))
	fountains = [corn + Vector2(1, 1.5), friars + Vector2(-3.5, -5), chapel + Vector2(1, -1)]
	wells = [Vector3(Plan1478.square("Hof").x + 5, Plan1478.square("Hof").y + 6, 25)]
	carts = [Vector3(corn.x + 8.5, corn.y - 2, 30), Vector3(chapel.x - 8, chapel.y + 5, 110), Vector3(friars.x + 5, friars.y + 6, 20)]
	hay = [chapel + Vector2(8, 6)]
	piles = [corn + Vector2(-9, -3), corn + Vector2(3.5, -9.5), wine + Vector2(-8, -3.5), chapel + Vector2(9, -3)]
	stalls.assign(stalls.map(_off_the_way.bind(STALL)).filter(_is_free.bind(STALL)))
	carts.assign(carts.map(_off_the_way.bind(CART)).filter(_is_free.bind(CART)))
	hay.assign(hay.map(func(at: Vector2) -> Vector2: return _beside_ways(at, CART)))
	piles.assign(piles.map(func(at: Vector2) -> Vector2: return _beside_ways(at, CART)))
	fountains.assign(fountains.map(func(at: Vector2) -> Vector2: return _beside_ways(at, 2.1)))
	# Between the houses on the Reuss: below the trade house and below the butchers.
	stages = [Vector4(-70.5, 40.8, -64.3, 50.4), Vector4(-109.8, 67.0, -104.8, 77.0)]


## What still stands in a street after moving is left out.
func _is_free(thing: Vector3, size: float) -> bool:
	var at := Vector2(thing.x, thing.y)
	return at.distance_to(_beside_ways(at, size)) < 0.3


func _off_the_way(thing: Vector3, size: float) -> Vector3:
	var at: Vector2 = _beside_ways(Vector2(thing.x, thing.y), size)
	return Vector3(at.x, at.y, thing.z)


## Moves a thing aside until people can pass along the middle of every street.
func _beside_ways(at: Vector2, size: float) -> Vector2:
	for turn: int in 10:
		for street: Array in Plan1478.streets():
			var room: float = size + float(street[1]) * FREE_SHARE + SHOULDER
			var way: PackedVector2Array = GradedWay.round_off(street[2])
			for i: int in way.size() - 1:
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, way[i], way[i + 1])
				var away: float = at.distance_to(near)
				if away < room and away > 0.01:
					at = near + (at - near) / away * room
	return at
