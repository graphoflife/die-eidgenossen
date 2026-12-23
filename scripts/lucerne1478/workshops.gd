class_name Workshops1478
extends RefCounted
## Workshops, goods places, inns and wash meadows of 1478. That a town like this
## had them is plausible; where each lay is a guess, see tools/find_works_1478.gd.
## The things themselves are drawn by trade_sites.gd, harbour.gd and others.

const Site := LucernePlan.Site
## Inns, the cooper: the house nearest to this point shows its trade.
const FRONTS: Array[Array] = [[Vector2(-176, -4), Site.TAVERN], [Vector2(-84, -12), Site.TAVERN], [Vector2(-86, 208), Site.TAVERN], [Vector2(-418, 108), Site.TAVERN],
	[Vector2(30, -66), Site.TAVERN], [Vector2(-60, -56), Site.COOPER], [Vector2(-244, 206), Site.COOPER], [Vector2(-202, 257), Site.HOSPITAL], [Vector2(-97, 185), Site.TAVERN]]
const CLAY := Color(0.27, 0.17, 0.095, 1.0)
const BRICK := Color(0.42, 0.155, 0.075, 1.0)


static func plan(shape: TerrainShape, hand_out: Callable) -> void:
	for front: Array in FRONTS:
		var house: Dictionary = _house_near(front[0])
		hand_out.call(house.at, TradeSites._house_front.bind(house, front[1]))
	for work: Dictionary in Plan1478.works():
		var at: Vector2 = work.at
		var place := Transform3D(Basis(Vector3.UP, work.facing), shape.on_ground(at))
		var draw: Callable = {
			&"warehouse": _warehouse, &"bakehouse": TradeSites._bakehouse, &"dyers": TradeSites._dyers, &"tanners": _tanners, &"log_yard": _log_yard,
			&"hostel": _hostel, &"smithy": _smithy, &"wagon_maker": TradeSites._wagon_maker, &"rope_walk": TradeSites._rope_walk,
			&"boat_builder": TradeSites._boat_builder, &"mason": TradeSites._mason, &"lime_kiln": TradeSites._lime_kiln, &"brick_kiln": _brick_yard,
			&"wine_press": TradeSites._press, &"cider_press": TradeSites._press, &"bleaching": _bleaching, &"fish_tanks": _fish_tanks, &"hoist": _hoist,
			&"herb_garden": _herb_garden, &"hospital_court": _hospital_court, &"inn_court": _inn_court,
		}[work.kind]
		hand_out.call(at, draw.bind(place, work.kind == &"wine_press") if draw == TradeSites._press else draw.bind(place))


static func _house_near(at: Vector2) -> Dictionary:
	var best: Dictionary = Plan1478.houses()[0]
	for house: Dictionary in Plan1478.houses():
		if at.distance_squared_to(house.at) < at.distance_squared_to(best.at):
			best = house
	return best


static func _spot(place: Transform3D, x: float, z: float) -> Vector2:
	var at: Vector3 = place * Vector3(x, 0, z)
	return Vector2(at.x, at.z)


static func _building(site: SiteSketch, place: Transform3D, kind: FieldsPlan.Build, x: float, z: float, size: Vector2, turned: float = 0.0) -> void:
	FarmBuildings.draw(site, [kind, _spot(place, x, z), rad_to_deg(place.basis.get_euler().y) + turned, size.x, size.y])


## Goods wait beside the doors of the warehouse.
static func _warehouse(site: SiteSketch, place: Transform3D) -> void:
	TradeSites._warehouse(site, place)
	for i: int in 4:
		var spot: Transform3D = TradeSites._on(site, place, -4.9, -2.4 + i * 1.05)
		StreetProps.barrel(site.near, site.local(spot), site.rng, 1.05)
		site.solid(spot.origin + Vector3.UP * 0.45, Vector3(0.8, 1.0, 0.9), place.basis)
	for i: int in 2:
		StreetProps.crate(site.near, site.local(TradeSites._on(site, place, 4.9, -1.6 + i * 1.3, 0.2 * i)), site.rng)


static func _hostel(site: SiteSketch, place: Transform3D) -> void:
	_building(site, place, FieldsPlan.Build.HOUSE, 0.0, 0.0, Vector2(10.0, 8.5))
	TradeSites._hostel(site, place, Vector2(place.origin.x, place.origin.z))


## The house stands left, the forge under its roof on the right.
static func _smithy(site: SiteSketch, place: Transform3D) -> void:
	_building(site, place, FieldsPlan.Build.HOUSE, -2.8, 0.0, Vector2(8.0, 7.5))
	TradeSites._smithy(site, TradeSites._on(site, place, -2.8, 0.0))


static func _tanners(site: SiteSketch, place: Transform3D) -> void:
	for i: int in 3:
		for k: int in 2:
			RiverFront.tan_vat(site, TradeSites._on(site, place, -4.4 + i * 2.1, -1.6 + k * 2.1).origin, place.basis)
	for i: int in 3:
		RiverFront.stretched_hide(site, TradeSites._on(site, place, 3.6, -2.4 + i * 1.9).origin, place.basis * Basis(Vector3.UP, 0.15 * i))


static func _log_yard(site: SiteSketch, place: Transform3D) -> void:
	TradeSites._log_yard(site, _spot(place, -1.6, -2.8), _spot(place, 3.6, 0.0))


static func _brick_yard(site: SiteSketch, place: Transform3D) -> void:
	_building(site, place, FieldsPlan.Build.KILN, -5.0, 0.0, Vector2(7.0, 7.0))
	_building(site, place, FieldsPlan.Build.SHED, 5.2, -3.6, Vector2(7.0, 4.6))
	for i: int in 2:
		var heap: Vector3 = TradeSites._on(site, place, 1.6 + i * 3.4, 4.6).origin
		site.base.stick(heap - Vector3.UP * 0.3 - site.origin, heap + Vector3.UP * 0.8 - site.origin, 1.5, 0.3, 9, CLAY)
		site.solid(heap + Vector3.UP * 0.2, Vector3(1.6, 1.0, 1.6))
	# Fired tiles in rows, ready for the roofs of the town.
	for row: int in 3:
		var stack: Transform3D = TradeSites._on(site, place, 2.6 + row * 1.9, 1.2)
		for layer: int in 4:
			for i: int in 5:
				site.block(stack * Vector3(0, 0.12 + layer * 0.22, (i - 2) * 0.34), Vector3(1.0, 0.20, 0.31), site.shade(BRICK, 0.22), stack.basis)
		site.solid(stack * Vector3(0, 0.4, 0), Vector3(1.0, 0.95, 1.7), stack.basis)


static func _bleaching(site: SiteSketch, place: Transform3D) -> void:
	for i: int in 8:
		if i != 3:
			Yards._linen(site, _spot(place, (i - 3.5) * 2.7, -7.2), _spot(place, (i - 3.5) * 2.7 + 0.3, 7.0))


static func _area(place: Transform3D, x: float, z: float) -> PackedVector2Array:
	return [_spot(place, -x, z), _spot(place, x, z), _spot(place, x, -z), _spot(place, -x, -z)]


## The friars grow what helps the sick: beds of herbs, hives, a fence, a well.
static func _herb_garden(site: SiteSketch, place: Transform3D) -> void:
	Yards.draw_yard(site, _area(place, 6.2, 4.6), GroundsPlan.Use.HERBS)
	_well(site, TradeSites._on(site, place, 4.2, -2.6))
	StreetProps.bench(site.near, site.local(TradeSites._on(site, place, 1.0, -3.8)), 1.8, site.rng)


## Behind the hospital: a well, washing, wood for the kitchen, a bench in the sun, a few beds.
static func _hospital_court(site: SiteSketch, place: Transform3D) -> void:
	_well(site, TradeSites._on(site, place, 0.0, 0.3))
	for i: int in 3:
		YardParts.bed(site, _spot(place, -6.2 + i * 1.7, -4.2), _spot(place, -6.2 + i * 1.7, -0.6), 1.1, i)
	StreetProps.bench(site.near, site.local(TradeSites._on(site, place, 3.8, -3.9)), 2.2, site.rng)
	StreetProps.firewood(site.near, site.local(TradeSites._on(site, place, -4.6, 3.8)), site.rng, 3.2, 7)
	site.solid(TradeSites._on(site, place, -4.6, 3.8).origin + Vector3.UP * 0.6, Vector3(3.2, 1.3, 0.7), place.basis)
	var posts: Array[Vector3] = [TradeSites._on(site, place, 2.6, 2.9).origin, TradeSites._on(site, place, 6.4, 2.6).origin]
	for foot: Vector3 in posts:
		site.pile(foot - Vector3.UP * 0.4, foot + Vector3.UP * 2.1, 0.06, BuildingParts.OLD_LOG)
		site.solid(foot + Vector3.UP, Vector3(0.2, 2.0, 0.2))
	StreetProps.washing(site.near, posts[0] + Vector3.UP * 2.0 - site.origin, posts[1] + Vector3.UP * 2.0 - site.origin, site.rng)


## Where guests leave horses and carts.
static func _inn_court(site: SiteSketch, place: Transform3D) -> void:
	var rail: Transform3D = TradeSites._on(site, place, -3.2, -2.9)
	for x: float in [-1.7, 0.0, 1.7]:
		site.pile(rail * Vector3(x, -0.4, 0), rail * Vector3(x, 1.05, 0), 0.08, site.shade(BuildingParts.OLD_LOG))
	site.base.stick(rail * Vector3(-1.9, 0.95, 0) - site.origin, rail * Vector3(1.9, 0.95, 0) - site.origin, 0.055, 0.05, 5, BuildingParts.OLD_LOG)
	site.solid(rail * Vector3(0, 0.5, 0), Vector3(3.8, 1.1, 0.2), rail.basis)
	Yards._trough(site, _spot(place, -3.2, -1.4), place.basis.get_euler().y)
	StreetProps.hay(site.near, site.local(TradeSites._on(site, place, -5.6, 1.4)), site.rng, 0.8)
	for i: int in 2:
		var cart: Transform3D = TradeSites._on(site, place, 0.8 + i * 2.2, -1.9, 0.15 - 0.3 * i)
		StreetProps.handcart(site.near, site.local(cart), site.rng)
		site.solid(cart * Vector3(0, 0.5, 0), Vector3(1.1, 1.2, 1.5), cart.basis)
	for i: int in 4:
		var spot: Transform3D = TradeSites._on(site, place, 5.2, -1.4 + i * 0.95)
		StreetProps.barrel(site.near, site.local(spot), site.rng, 1.1)
		site.solid(spot.origin + Vector3.UP * 0.45, Vector3(0.8, 1.0, 0.9), place.basis)


static func _well(site: SiteSketch, at: Transform3D) -> void:
	StreetProps.well(site.base, site.local(at), site.rng, TownParts.STONE)
	site.solid(at * Vector3(0, 0.5, 0), Vector3(1.7, 1.4, 1.7), at.basis)


## Slatted boxes at the quay keep the catch alive.
static func _fish_tanks(site: SiteSketch, place: Transform3D) -> void:
	for i: int in 3:
		var at: Vector3 = place * Vector3((i - 1) * 3.4, 0, 2.0)
		TradeSites._fish_tank(site, Vector3(at.x, 0.08, at.z), place.basis * Basis(Vector3.UP, site.rng.randf_range(-0.08, 0.08)))


static func _hoist(site: SiteSketch, place: Transform3D) -> void:
	Harbour._hoist(site, TradeSites._on(site, place, 0.0, -1.6).origin, place.basis.get_euler().y)
