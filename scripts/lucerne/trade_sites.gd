class_name TradeSites
extends RefCounted
## What makes the workplaces and inns of LucernePlan.SITES readable from the
## street: signs, tools, stacks of goods, work half done.

const Site := LucernePlan.Site
const IRON := Color(0.075, 0.070, 0.066, 0.0)
const ASH := Color(0.050, 0.045, 0.042, 1.0)
const BLOCK := Color(0.520, 0.485, 0.400, 1.0)
const ROPE := Color(0.330, 0.250, 0.135, 0.0)
const MEAT := Color(0.300, 0.065, 0.045, 0.0)


static func plan(shape: LucerneShape, hand_out: Callable) -> void:
	for entry: Array in LucernePlan.SITES:
		var at: Vector2 = entry[2]
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(entry[3])), shape.on_ground(at))
		match entry[1]:
			Site.TAVERN, Site.HOSPITAL, Site.COOPER:
				var house: Dictionary = LucernePlan.house_near(at)
				hand_out.call(house.at, _house_front.bind(house, entry[1]))
			Site.HOSTEL:
				hand_out.call(at, _hostel.bind(place))
			Site.WAREHOUSE:
				hand_out.call(at, _warehouse.bind(place))
			Site.SAW_MILL:
				hand_out.call(Vector2(-291, 28), _log_yard)
			Site.BAKEHOUSE:
				hand_out.call(at, _bakehouse.bind(place))
			Site.BUTCHERS:
				hand_out.call(at, _butchers.bind(place))
			Site.FISH_TANKS:
				hand_out.call(at, _fish_tanks.bind(shape.shore(false)))
			Site.WINE_PRESS:
				hand_out.call(at, _press.bind(place, true))
			Site.CIDER_PRESS:
				hand_out.call(at, _press.bind(place, false))
			Site.DYERS:
				hand_out.call(at, _dyers.bind(place))
			Site.SMITHY:
				hand_out.call(at, _smithy.bind(place))
			Site.WAGON_MAKER:
				hand_out.call(at, _wagon_maker.bind(place))
			Site.ROPE_WALK:
				hand_out.call(at, _rope_walk.bind(place))
			Site.BOAT_BUILDER:
				hand_out.call(at, _boat_builder.bind(place))
			Site.MASON:
				hand_out.call(at, _mason.bind(place))
			Site.LIME_KILN:
				hand_out.call(at, _lime_kiln.bind(place))
			Site.BRICK_KILN:
				hand_out.call(at, _brick_yard)


## Things stand on the ground at x (right) and z (towards the front) of a place.
static func _on(site: SiteSketch, place: Transform3D, x: float, z: float, turn: float = 0.0) -> Transform3D:
	var p: Vector3 = place * Vector3(x, 0, z)
	return Transform3D(place.basis * Basis(Vector3.UP, turn), site.ground(Vector2(p.x, p.z)))


## Iron arm with a painted board. Taverns hang out a wreath as well.
static func _sign(site: SiteSketch, place: Transform3D, color: Color, wreath: bool) -> void:
	var o: Transform3D = site.local(place)
	site.near.stick(o * Vector3.ZERO, o * Vector3(0, 0, 1.35), 0.028, 0.020, 5, IRON)
	site.near.stick(o * Vector3(0, -0.6, 0), o * Vector3(0, -0.02, 0.85), 0.018, 0.018, 4, IRON)
	for z: float in [0.62, 1.22]:
		site.near.stick(o * Vector3(0, 0, z), o * Vector3(0, -0.2, z), 0.010, 0.010, 3, IRON)
	site.near.box(o * Vector3(0, -0.50, 0.92), Vector3(0.06, 0.62, 0.78), TownParts.BEAM * 1.3, o.basis)
	site.near.box(o * Vector3(0, -0.50, 0.92), Vector3(0.08, 0.48, 0.64), color, o.basis)
	if wreath:
		for i: int in 10:
			var angle: float = TAU * i / 10.0
			site.leaves(place * Vector3(0, -1.05 + sin(angle) * 0.22, 0.92 + cos(angle) * 0.22), place.basis * Vector3(0.3, sin(angle), cos(angle)), 0.22, Color(0.06, 0.16, 0.04))


static func _house_front(site: SiteSketch, house: Dictionary, what: int) -> void:
	var turn := Basis(Vector3.UP, house.facing)
	var size: Vector2 = house.size
	var front := Vector2(turn.z.x, turn.z.z) * (size.y * 0.5 + 0.35)
	var street: Vector3 = site.ground(house.at + front)
	var place := Transform3D(turn, street)
	var side: float = -size.x * 0.5
	match what:
		Site.TAVERN:
			_sign(site, place * Transform3D(Basis.IDENTITY, Vector3(-side - 0.35, 3.15, -0.35)), [Color(0.45, 0.05, 0.03, 0.0), Color(0.05, 0.13, 0.30, 0.0), Color(0.52, 0.32, 0.06, 0.0)][int(house.seed) % 3], true)
			StreetProps.barrel(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(side + 0.35, 0, 0.15))), site.rng)
			StreetProps.bench(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(-side - 1.2, 0, 0.12))), 1.5, site.rng)
			site.solid(place * Vector3(-side - 1.2, 0.3, 0.12), Vector3(1.5, 0.6, 0.4), turn)
		Site.COOPER:
			for i: int in 3:
				StreetProps.barrel(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(-side - 0.45 - i * 0.78, 0, 0.12))), site.rng, 0.9 + 0.1 * i)
			site.solid(place * Vector3(-side - 1.2, 0.4, 0.12), Vector3(2.3, 0.9, 0.7), turn)
		_:
			# Hospital: a cross over the door, a bench and a box for alms.
			for bar: Vector3 in [Vector3(0.20, 1.15, 0.12), Vector3(0.80, 0.20, 0.12)]:
				site.near.box(place * Vector3(0, 3.6 + (0.12 if bar.x > bar.y else 0.0), -0.28) - site.origin, bar, Color(0.40, 0.05, 0.035, 0.0), turn)
			StreetProps.bench(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(-side - 1.1, 0, 0.12))), 1.7, site.rng)
			site.near.box(place * Vector3(side + 0.4, 0.9, 0.0) - site.origin, Vector3(0.34, 0.42, 0.30), site.shade(BuildingParts.PLANK), turn)
			site.post(place * Vector3(side + 0.4, -0.2, 0), place * Vector3(side + 0.4, 0.7, 0), 0.06, BuildingParts.OLD_LOG)


## The house and its barn stand in FieldsPlan; here is the yard of the hostel.
static func _hostel(site: SiteSketch, place: Transform3D, house := Vector2(-184, 141)) -> void:
	_sign(site, Transform3D(place.basis, site.ground(house, 3.6)) * Transform3D(Basis.IDENTITY, Vector3(4.6, 0, 4.25)), Color(0.52, 0.32, 0.06, 0.0), true)
	# Rail for horses, trough, a loaded cart.
	var rail: Transform3D = _on(site, place, -7.8, 3.2, PI * 0.5)
	for x: float in [-1.6, 1.6]:
		site.pile(rail * Vector3(x, -0.4, 0), rail * Vector3(x, 1.05, 0), 0.08, site.shade(BuildingParts.OLD_LOG))
	site.base.stick(rail * Vector3(-1.8, 0.95, 0) - site.origin, rail * Vector3(1.8, 0.95, 0) - site.origin, 0.055, 0.05, 5, site.shade(BuildingParts.OLD_LOG))
	site.solid(rail * Vector3(0, 0.5, 0), Vector3(3.6, 1.1, 0.2), rail.basis)
	var spot: Vector3 = _on(site, place, -9.4, 3.0).origin
	Yards._trough(site, Vector2(spot.x, spot.z), deg_to_rad(170))
	var cart: Transform3D = _on(site, place, 6.6, 1.5, 0.5)
	StreetProps.handcart(site.near, site.local(cart), site.rng)
	site.solid(cart * Vector3(0, 0.5, 0), Vector3(1.1, 1.2, 1.5), cart.basis)


## Goods house: stone below, wide doors towards the water, a hoist in the gable.
static func _warehouse(site: SiteSketch, place: Transform3D) -> void:
	var size := Vector2(8.6, 7.4)
	var at: Transform3D = place.translated(Vector3.UP * 0.1)
	const EAVES: float = 5.6
	FarmBuildings._walls(site, at, size, -1.5, 2.9, TownParts.STONE)
	FarmBuildings._walls(site, at, size + Vector2(0.3, 0.3), 2.9, EAVES, site.shade(BuildingParts.LOG, 0.06))
	FarmBuildings._gables(site, at, size + Vector2(0.3, 0.3), EAVES, 3.9, site.shade(BuildingParts.PLANK * 0.9))
	FarmBuildings.saddle(site, at, size + Vector2(0.3, 0.3), EAVES, 3.9, 0.9, 0.0, TownParts.OLD_TILE)
	FarmBuildings._opening(site, at, Vector3(0, 1.3, size.y * 0.5), Vector2(2.6, 2.5), 0, true)
	FarmBuildings._opening(site, at, Vector3(0, 1.3, -size.y * 0.5), Vector2(2.2, 2.5), 2, true)
	FarmBuildings._opening(site, at, Vector3(0, 4.3, size.y * 0.5 + 0.15), Vector2(1.5, 1.7), 0, true)
	FarmBuildings._opening(site, at, Vector3(0, 6.9, size.y * 0.5 + 0.15), Vector2(1.3, 1.5), 0, true)
	for x: float in [-3.0, 3.0]:
		FarmBuildings._opening(site, at, Vector3(x, 4.3, size.y * 0.5 + 0.15), Vector2(0.6, 0.6), 0, false)
		FarmBuildings._opening(site, at, Vector3(x, 1.9, -size.y * 0.5), Vector2(0.6, 0.6), 2, false)
	# Beam with a rope and a bale on it.
	site.block(at * Vector3(0, 8.6, size.y * 0.5 + 0.7), Vector3(0.22, 0.24, 1.9), TownParts.BEAM, at.basis)
	site.near.stick(at * Vector3(0, 8.5, size.y * 0.5 + 1.45) - site.origin, at * Vector3(0, 3.6, size.y * 0.5 + 1.45) - site.origin, 0.022, 0.022, 4, ROPE)
	site.near.box(at * Vector3(0, 3.25, size.y * 0.5 + 1.45) - site.origin, Vector3(0.8, 0.7, 0.6), Color(0.45, 0.36, 0.22, 0.35), at.basis * Basis(Vector3.UP, 0.4))
	site.solid(at * Vector3(0, 2.2, 0), Vector3(size.x + 0.3, 7.0, size.y + 0.3), at.basis)
	for i: int in 3:
		StreetProps.barrel(site.near, site.local(_on(site, place, -3.7 + i * 0.75, 4.2)), site.rng)
	StreetProps.sacks(site.near, site.local(_on(site, place, 3.3, 4.2)), site.rng)
	site.solid(_on(site, place, -2.95, 4.2).origin + Vector3.UP * 0.4, Vector3(2.3, 0.9, 0.7), place.basis)
	site.solid(_on(site, place, 3.3, 4.2).origin + Vector3.UP * 0.3, Vector3(1.1, 0.7, 0.7), place.basis)


## Trunks that wait for the saw, and boards stacked with air between them.
static func _log_yard(site: SiteSketch, logs := Vector2(-291, 27.5), boards := Vector2(-284, 38)) -> void:
	for i: int in 2:
		YardParts.timber_stack(site, logs + Vector2(0, i * 5.2), 1.5 + i * 0.1, 6.0)
	_boards(site, Transform3D(Basis(Vector3.UP, 0.1), site.ground(boards)))


static func _boards(site: SiteSketch, place: Transform3D) -> void:
	for layer: int in 8:
		site.block(place * Vector3(site.rng.randf_range(-0.05, 0.05), 0.16 + layer * 0.13, 0), Vector3(1.5, 0.06, 4.2), site.shade(BuildingParts.CUT_WOOD * 0.75, 0.15), place.basis)
		for z: float in [-1.7, 0.0, 1.7]:
			site.near.box(place * Vector3(0, 0.10 + layer * 0.13, z) - site.origin, Vector3(1.5, 0.06, 0.09), BuildingParts.OLD_LOG, place.basis)
	site.solid(place * Vector3(0, 0.5, 0), Vector3(1.5, 1.3, 4.2), place.basis)


## Low stone house with the round back of the oven and a broad chimney.
static func _bakehouse(site: SiteSketch, place: Transform3D) -> void:
	var size := Vector2(5.4, 5.2)
	var at: Transform3D = place.translated(Vector3.UP * 0.1)
	FarmBuildings._walls(site, at, size, -1.2, 2.7, TownParts.STONE)
	FarmBuildings._gables(site, at, size, 2.7, 2.3, TownParts.WHITE)
	FarmBuildings.saddle(site, at, size, 2.7, 2.3, 0.5, 0.0, TownParts.OLD_TILE)
	FarmBuildings._opening(site, at, Vector3(-0.9, 1.0, size.y * 0.5), Vector2(1.1, 1.9), 0, true)
	FarmBuildings._opening(site, at, Vector3(1.2, 1.35, size.y * 0.5), Vector2(1.2, 0.8), 0, false)
	site.block(at * Vector3(1.4, 4.4, -1.2), Vector3(1.1, 3.6, 1.0), TownParts.STONE * 0.9, at.basis)
	site.block(at * Vector3(1.4, 6.25, -1.2), Vector3(1.35, 0.18, 1.25), TownParts.STONE * 1.2, at.basis)
	# The oven bulges out behind.
	var last := Vector2(1.75, -0.8)
	for ring: Vector2 in [Vector2(1.70, 0.9), Vector2(1.40, 1.5), Vector2(0.85, 1.95), Vector2(0.05, 2.15)]:
		site.base.stick(at * Vector3(0, last.y, -size.y * 0.5 - 0.7) - site.origin, at * Vector3(0, ring.y, -size.y * 0.5 - 0.7) - site.origin, last.x, ring.x, 14, Color(0.45, 0.36, 0.25, 1.0))
		last = ring
	site.solid(at * Vector3(0, 0.6, -size.y * 0.5 - 0.7), Vector3(3.0, 3.0, 3.0), at.basis)
	site.solid(at * Vector3(0, 1.0, 0), Vector3(size.x + 0.2, 4.4, size.y + 0.2), at.basis)
	StreetProps.firewood(site.near, site.local(_on(site, place, size.x * 0.5 + 0.4, 0.2, PI * 0.5)), site.rng, 3.6, 8)
	site.solid(_on(site, place, size.x * 0.5 + 0.4, 0.2).origin + Vector3.UP * 0.6, Vector3(0.7, 1.4, 3.6), place.basis)
	ShopGoods.lay_out(site.near, site.local(at * Transform3D(Basis.IDENTITY, Vector3(1.2, 0.98, size.y * 0.5 + 0.2))), 1.2, ShopGoods.Trade.BAKER, site.rng)
	site.near.box(at * Vector3(1.2, 0.92, size.y * 0.5 + 0.2) - site.origin, Vector3(1.4, 0.07, 0.45), BuildingParts.PLANK, at.basis)


## Open hall on posts, so that the air keeps the meat cool.
static func _butchers(site: SiteSketch, place: Transform3D) -> void:
	var size := Vector2(10.5, 5.6)
	var turned := Transform3D(place.basis * Basis(Vector3.UP, PI * 0.5), place.origin + Vector3.UP * 0.1)
	for i: int in 5:
		for z: float in [-1.0, 1.0]:
			var x: float = (i / 4.0 - 0.5) * (size.x - 0.4)
			var foot: Vector3 = _on(site, place, x, z * size.y * 0.46).origin
			site.block(foot + Vector3.UP * 0.1, Vector3(0.55, 0.7, 0.55), site.shade(TownParts.STONE, 0.1), place.basis)
			site.block(foot + Vector3.UP * 1.75, Vector3(0.26, 2.7, 0.26), TownParts.BEAM * 1.3, place.basis)
			site.solid(foot + Vector3.UP * 1.4, Vector3(0.45, 3.0, 0.45), place.basis)
			if i < 4:
				site.block(place * Vector3(x + size.x / 8.0, 2.62, z * size.y * 0.46), Vector3(1.3, 0.14, 0.14), TownParts.BEAM * 1.3, place.basis)
	site.block(place * Vector3(0, 3.15, 0), Vector3(size.x, 0.26, size.y), TownParts.BEAM * 1.2, place.basis)
	FarmBuildings._gables(site, turned, Vector2(size.y, size.x), 3.2, 2.5, site.shade(BuildingParts.PLANK * 0.85))
	FarmBuildings.saddle(site, turned, Vector2(size.y, size.x), 3.2, 2.5, 0.7, 0.0, TownParts.OLD_TILE)
	for i: int in 3:
		var block: Vector3 = _on(site, place, (i - 1) * 3.1, 0.2).origin
		site.base.cut_log(block - site.origin, block + Vector3.UP * 0.82 - site.origin, 0.42, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD * 0.8, 10)
		site.solid(block + Vector3.UP * 0.4, Vector3(0.8, 0.9, 0.8))
		site.near.box(block + Vector3(0.05, 0.90, 0) - site.origin, Vector3(0.42, 0.14, 0.28), site.shade(MEAT, 0.2), place.basis * Basis(Vector3.UP, i * 0.7))
		# Halves of pork on hooks.
		for k: int in 3:
			var hook: Vector3 = place * Vector3((i - 1) * 3.1 - 0.7 + k * 0.7, 2.95, -1.6)
			site.near.stick(hook - site.origin, hook - Vector3.UP * 0.35 - site.origin, 0.012, 0.012, 3, IRON)
			site.near.stick(hook - Vector3.UP * 0.35 - site.origin, hook - Vector3.UP * 0.85 - site.origin, 0.07, 0.17, 7, site.shade(MEAT * 1.4, 0.2))
			site.near.stick(hook - Vector3.UP * 0.85 - site.origin, hook - Vector3.UP * 1.35 - site.origin, 0.17, 0.08, 7, site.shade(Color(0.46, 0.25, 0.18, 0.0), 0.15))


## Slatted boxes in the river keep the catch alive until market day.
static func _fish_tanks(site: SiteSketch, shore: ShoreLine) -> void:
	var from: int = shore.nearest(Vector2(26, -61))
	for i: int in 3:
		var k: int = from + i * 4
		var at: Vector2 = shore.beside(k, -2.05)
		var turn: Basis = Basis(Vector3.UP, atan2(shore.inland[k].x, shore.inland[k].y) + site.rng.randf_range(-0.08, 0.08))
		_fish_tank(site, Vector3(at.x, LucerneShape.LEVEL + 0.08, at.y), turn)
	RiverFront._net(site, shore.beside(from + 1, 0.0), shore.beside(from + 7, 0.0))


static func _fish_tank(site: SiteSketch, middle: Vector3, turn: Basis) -> void:
	for side: float in [-1.0, 1.0]:
		for row: int in 3:
			site.block(middle + turn * Vector3(0, row * 0.17 - 0.12, side * 0.65), Vector3(2.6, 0.13, 0.06), site.shade(BuildingParts.OLD_LOG * 0.8, 0.2), turn)
			site.block(middle + turn * Vector3(side * 1.3, row * 0.17 - 0.12, 0), Vector3(0.06, 0.13, 1.3), site.shade(BuildingParts.OLD_LOG * 0.8, 0.2), turn)
	site.block(middle + turn * Vector3(-0.65, 0.34, 0), Vector3(1.28, 0.06, 1.34), site.shade(BuildingParts.OLD_LOG), turn)
	site.block(middle + turn * Vector3(0.75, 0.62, 0.5), Vector3(1.2, 0.06, 1.2), site.shade(BuildingParts.OLD_LOG), turn * Basis(Vector3.RIGHT, 1.1))
	site.solid(middle, Vector3(2.7, 0.8, 1.4), turn)
	for x: float in [-1.45, 1.45]:
		var post: Vector3 = middle + turn * Vector3(x, 0, 0)
		site.pile(post - Vector3.UP * 2.0, post + Vector3.UP * 0.9, 0.09, site.shade(BuildingParts.OLD_LOG * 0.8))


## Under an open roof: a beam press for wine, or a stone trough with a rolling
## stone for apples.
static func _press(site: SiteSketch, place: Transform3D, wine: bool) -> void:
	var size := Vector2(6.4, 7.6)
	var high: float = -INF
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			high = maxf(high, _on(site, place, x * size.x, z * size.y).origin.y)
	var at := Transform3D(place.basis, Vector3(place.origin.x, high + 0.1, place.origin.z))
	FarmBuildings._foot(site, at, size, 0.1)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			site.block(at * Vector3(x * size.x * 0.46, 1.6, z * size.y * 0.46), Vector3(0.26, 3.2, 0.26), site.shade(TownParts.BEAM * 1.3), at.basis)
		site.block(at * Vector3(x * size.x * 0.46, 3.15, 0), Vector3(0.24, 0.24, size.y), TownParts.BEAM * 1.3, at.basis)
	site.block(at * Vector3(0, 1.5, -size.y * 0.47), Vector3(size.x, 3.0, 0.14), site.shade(BuildingParts.OLD_LOG), at.basis)
	FarmBuildings._gables(site, at, size, 3.2, 2.9, site.shade(BuildingParts.PLANK * 0.85))
	FarmBuildings.saddle(site, at, size, 3.2, 2.9, 0.9, 0.0, FarmBuildings.SHINGLES)
	if wine:
		site.block(at * Vector3(0, 0.5, -0.6), Vector3(2.3, 0.45, 2.3), TownParts.STONE * 1.1, at.basis)
		TownParts.prism(site.base, at * Vector3(0, 0.7, -0.6) - site.origin, 0.85, 0.9, 12, site.shade(BuildingParts.OLD_LOG))
		site.base.disc(at * Vector3(0, 1.6, -0.6) - site.origin, Vector3.UP, 0.85, 12, BuildingParts.PLANK * 0.7)
		site.base.cut_log(at * Vector3(0, 1.9, -3.2) - site.origin, at * Vector3(0, 2.3, 3.4) - site.origin, 0.25, site.shade(BuildingParts.LOG), BuildingParts.CUT_WOOD, 8)
		site.base.stick(at * Vector3(0, 0.1, 3.0) - site.origin, at * Vector3(0, 2.7, 3.0) - site.origin, 0.10, 0.10, 8, BuildingParts.CUT_WOOD * 0.7)
		site.base.cut_log(at * Vector3(0, 0.0, 3.0) - site.origin, at * Vector3(0, 0.7, 3.0) - site.origin, 0.5, TownParts.STONE, TownParts.STONE, 10)
	else:
		for i: int in 14:
			var turn := Basis(Vector3.UP, TAU * i / 14.0)
			for ring: float in [1.45, 2.05]:
				site.block(at * (turn * Vector3(0, 0.38, ring)), Vector3(ring * 0.47, 0.6, 0.16), site.shade(TownParts.STONE, 0.12), at.basis * turn)
			site.near.box(at * (turn * Vector3(0, 0.3, 1.75)) - site.origin, Vector3(0.82, 0.3, 0.45), site.shade(Color(0.34, 0.21, 0.06, 0.35), 0.2), at.basis * turn)
		site.base.cut_log(at * Vector3(-0.17, 1.0, 1.75) - site.origin, at * Vector3(0.17, 1.0, 1.75) - site.origin, 0.62, TownParts.STONE * 1.1, TownParts.STONE * 1.2, 14)
		site.base.stick(at * Vector3(0, 1.0, 0) - site.origin, at * Vector3(0, 1.0, 2.9) - site.origin, 0.07, 0.06, 6, BuildingParts.OLD_LOG)
		site.pile(at * Vector3(0, 0, 0), at * Vector3(0, 1.5, 0), 0.14, BuildingParts.OLD_LOG)
	site.solid(at * Vector3(0, 0.9, 0), Vector3(size.x, 3.4, size.y), at.basis)
	for i: int in 3:
		var spot: Transform3D = _on(site, place, size.x * 0.5 + 0.7, -1.2 + i * 0.95)
		StreetProps.barrel(site.near, site.local(spot), site.rng, 1.15)
		site.solid(spot.origin + Vector3.UP * 0.45, Vector3(0.8, 1.0, 0.8))


## Vats over fires, and lengths of dyed cloth on high poles.
static func _dyers(site: SiteSketch, place: Transform3D) -> void:
	for i: int in 2:
		var vat: Vector3 = _on(site, place, -3.4 + i * 2.3, 0.4).origin
		TownParts.prism(site.base, vat - Vector3.UP * 0.3 - site.origin, 0.75, 0.65, 10, TownParts.STONE * 0.8)
		site.base.stick(vat + Vector3.UP * 0.3 - site.origin, vat + Vector3.UP * 1.0 - site.origin, 0.60, 0.72, 12, Color(0.20, 0.085, 0.035, 0.0))
		var bath: Color = ShopGoods.DYED[i] * 0.6
		site.base.disc(vat + Vector3.UP * 0.92 - site.origin, Vector3.UP, 0.70, 12, Color(bath, 0.7))
		site.solid(vat + Vector3.UP * 0.4, Vector3(1.4, 1.3, 1.4))
	for i: int in 3:
		var a: Vector3 = _on(site, place, 0.6 + i * 1.7, -2.4).origin
		var b: Vector3 = _on(site, place, 0.6 + i * 1.7, 2.4).origin
		for foot: Vector3 in [a, b]:
			site.pile(foot - Vector3.UP * 0.4, foot + Vector3.UP * 3.3, 0.075, site.shade(BuildingParts.OLD_LOG))
			site.solid(foot + Vector3.UP * 1.2, Vector3(0.2, 3.0, 0.2))
		site.base.stick(a + Vector3.UP * 3.2 - site.origin, b + Vector3.UP * 3.2 - site.origin, 0.045, 0.045, 5, BuildingParts.OLD_LOG)
		for k: int in 3:
			var from: Vector3 = a.lerp(b, 0.10 + k * 0.29) + Vector3.UP * 3.24
			var to: Vector3 = a.lerp(b, 0.33 + k * 0.29) + Vector3.UP * 3.24
			StreetProps._cloth(site.near, from - site.origin, to - site.origin, site.rng.randf_range(1.6, 2.3), ShopGoods.DYED[(i + k) % ShopGoods.DYED.size()])


## The forge stands in the open under a lean-to beside the house.
static func _smithy(site: SiteSketch, place: Transform3D) -> void:
	# To the right of the house, which is eight metres wide.
	const X: float = 6.6
	for x: float in [X - 1.9, X + 1.9]:
		for z: float in [-1.9, 1.9]:
			var foot: Vector3 = _on(site, place, x, z).origin
			site.pile(foot - Vector3.UP * 0.4, foot + Vector3.UP * (2.9 if z < 0.0 else 2.35), 0.10, site.shade(BuildingParts.OLD_LOG))
			site.solid(foot + Vector3.UP, Vector3(0.25, 2.4, 0.25))
	var y: float = _on(site, place, X, 0.0).origin.y - place.origin.y
	site.roof(place * Vector3(X - 2.4, y + 2.25, 2.4), place * Vector3(X + 2.4, y + 2.25, 2.4), place * Vector3(X + 2.4, y + 3.05, -2.4), place * Vector3(X - 2.4, y + 3.05, -2.4), FarmBuildings.SHINGLES)
	var hearth: Transform3D = _on(site, place, X + 0.7, -1.2)
	site.block(hearth * Vector3(0, 0.4, 0), Vector3(1.7, 0.95, 1.1), TownParts.STONE, hearth.basis)
	site.block(hearth * Vector3(0, 0.90, 0.05), Vector3(1.2, 0.10, 0.7), ASH, hearth.basis)
	site.block(hearth * Vector3(0, 2.4, -0.2), Vector3(1.3, 1.5, 0.8), TownParts.STONE * 0.85, hearth.basis)
	site.block(hearth * Vector3(0, 3.9, -0.3), Vector3(0.75, 1.9, 0.6), TownParts.STONE * 0.85, hearth.basis)
	site.solid(hearth * Vector3(0, 0.8, 0), Vector3(1.7, 1.9, 1.1), hearth.basis)
	var anvil: Transform3D = _on(site, place, X - 0.6, 0.5)
	site.near.cut_log(anvil.origin - site.origin, anvil * Vector3(0, 0.55, 0) - site.origin, 0.27, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	site.near.box(anvil * Vector3(0, 0.63, 0) - site.origin, Vector3(0.22, 0.18, 0.15), IRON * 2.0, anvil.basis)
	site.near.box(anvil * Vector3(0, 0.77, 0) - site.origin, Vector3(0.52, 0.12, 0.19), IRON * 2.4, anvil.basis)
	site.near.stick(anvil * Vector3(0.26, 0.77, 0) - site.origin, anvil * Vector3(0.50, 0.80, 0) - site.origin, 0.07, 0.01, 6, IRON * 2.4)
	site.solid(anvil * Vector3(0, 0.4, 0), Vector3(0.6, 0.9, 0.6))
	StreetProps.barrel(site.near, site.local(_on(site, place, X - 1.3, -1.3)), site.rng, 0.9)
	for i: int in 2:
		var wheel: Transform3D = _on(site, place, X + 2.15, 0.3 + i * 0.5)
		StreetProps.wheel(site.near, wheel * Vector3(0, 0.55, 0) - site.origin, wheel.basis * Vector3(1, 0.25, 0).normalized(), 0.55)


static func _wagon_maker(site: SiteSketch, place: Transform3D) -> void:
	FarmBuildings.shed(site, Transform3D(place.basis, _on(site, place, 0.0, -3.4).origin + Vector3.UP * 0.12), Vector2(7.5, 4.4))
	# A wagon without its wheels stands on blocks.
	var wagon: Transform3D = _on(site, place, 1.6, 2.4, 0.25)
	for z: float in [-1.1, 1.1]:
		site.block(wagon * Vector3(0, 0.3, z), Vector3(1.0, 0.7, 0.35), site.shade(BuildingParts.OLD_LOG), wagon.basis)
		site.block(wagon * Vector3(0, 0.72, z), Vector3(1.75, 0.14, 0.14), BuildingParts.CUT_WOOD * 0.7, wagon.basis)
	for i: int in 5:
		site.block(wagon * Vector3((i - 2) * 0.24, 0.86, 0), Vector3(0.22, 0.06, 3.2), site.shade(BuildingParts.CUT_WOOD * 0.8, 0.2), wagon.basis)
	site.base.stick(wagon * Vector3(0, 0.72, 1.5) - site.origin, wagon * Vector3(0.1, 0.25, 4.0) - site.origin, 0.07, 0.05, 6, BuildingParts.CUT_WOOD * 0.7)
	site.solid(wagon * Vector3(0, 0.5, 0), Vector3(1.6, 1.1, 3.2), wagon.basis)
	for i: int in 4:
		var wheel: Transform3D = _on(site, place, -3.3 + i * 0.32, 0.2)
		StreetProps.wheel(site.near, wheel * Vector3(0, 0.62, 0) - site.origin, wheel.basis * Vector3(1, 0.2, 0).normalized(), 0.62)
	site.solid(_on(site, place, -2.8, 0.2).origin + Vector3.UP * 0.5, Vector3(1.4, 1.2, 1.2), place.basis)
	_boards(site, _on(site, place, -3.6, 3.6, 0.1))


## A long straight lane along the wall where hemp is twisted into rope.
static func _rope_walk(site: SiteSketch, place: Transform3D) -> void:
	const LONG: float = 56.0
	const TRESTLES: int = 9
	var last: Array[Vector3] = []
	for i: int in TRESTLES:
		var foot: Transform3D = _on(site, place, 0.0, (float(i) / (TRESTLES - 1) - 0.5) * LONG)
		for x: float in [-0.75, 0.75]:
			site.post(foot * Vector3(x * 1.1, -0.25, 0), foot * Vector3(x, 1.15, 0), 0.05, site.shade(BuildingParts.OLD_LOG))
		site.post(foot * Vector3(-0.95, 1.05, 0), foot * Vector3(0.95, 1.05, 0), 0.045, site.shade(BuildingParts.OLD_LOG))
		site.solid(foot * Vector3(0, 0.5, 0), Vector3(1.8, 1.3, 0.2), foot.basis)
		var now: Array[Vector3] = []
		for k: int in 3:
			site.post(foot * Vector3((k - 1) * 0.5 - 0.1, 1.05, 0), foot * Vector3((k - 1) * 0.5 - 0.1, 1.25, 0), 0.016, BuildingParts.PLANK, 3)
			now.append(foot * Vector3((k - 1) * 0.5, 1.12, 0))
		for k: int in last.size():
			var middle: Vector3 = (last[k] + now[k]) * 0.5 - Vector3.UP * 0.14
			site.near.stick(last[k] - site.origin, middle - site.origin, 0.020, 0.020, 4, ROPE)
			site.near.stick(middle - site.origin, now[k] - site.origin, 0.020, 0.020, 4, ROPE)
		last = now
	# At the end the great wheel that twists the strands, under a small roof.
	var end: Transform3D = _on(site, place, 0.0, LONG * 0.5 + 2.4)
	StreetProps.wheel(site.near, end * Vector3(0, 1.0, -0.6) - site.origin, end.basis.z, 0.85)
	FarmBuildings.shed(site, Transform3D(end.basis * Basis(Vector3.UP, PI), end * Vector3(0, 0.12, 1.9)), Vector2(4.2, 3.0))
	site.solid(end * Vector3(0, 0.8, -0.6), Vector3(1.7, 1.8, 0.3), end.basis)


## Ribs of a new barge on the stocks.
static func _boat_builder(site: SiteSketch, place: Transform3D) -> void:
	var stocks: Transform3D = _on(site, place, 0.0, 0.0, PI * 0.5)
	const LONG: float = 7.2
	for z: float in [-2.6, 0.0, 2.6]:
		site.block(stocks * Vector3(0, 0.2, z), Vector3(1.8, 0.5, 0.3), site.shade(BuildingParts.OLD_LOG), stocks.basis)
	for i: int in 3:
		site.block(stocks * Vector3((i - 1) * 0.36, 0.50, 0), Vector3(0.34, 0.08, LONG), site.shade(BuildingParts.CUT_WOOD * 0.8, 0.15), stocks.basis)
	for i: int in 9:
		var t: float = i / 4.0 - 1.0
		var wide: float = 0.95 * sqrt(1.0 - t * t * 0.7)
		var z: float = t * LONG * 0.46
		for side: float in [-1.0, 1.0]:
			site.near.stick(stocks * Vector3(side * 0.45, 0.56, z) - site.origin, stocks * Vector3(side * wide, 1.25 + t * t * 0.35, z) - site.origin, 0.05, 0.04, 5, site.shade(BuildingParts.CUT_WOOD * 0.75, 0.15))
		site.near.stick(stocks * Vector3(-0.5, 0.58, z) - site.origin, stocks * Vector3(0.5, 0.58, z) - site.origin, 0.045, 0.045, 4, BuildingParts.CUT_WOOD * 0.7)
	# One side is already planked.
	for row: int in 2:
		for i: int in 8:
			var a: float = i / 4.0 - 1.0
			var b: float = (i + 1) / 4.0 - 1.0
			var pa: Vector3 = stocks * Vector3(lerpf(0.5, 0.98 * sqrt(1.0 - a * a * 0.7), 0.35 + row * 0.45), 0.78 + row * 0.33 + a * a * 0.25, a * LONG * 0.46)
			var pb: Vector3 = stocks * Vector3(lerpf(0.5, 0.98 * sqrt(1.0 - b * b * 0.7), 0.35 + row * 0.45), 0.78 + row * 0.33 + b * b * 0.25, b * LONG * 0.46)
			site.block((pa + pb) * 0.5, Vector3(0.05, 0.34, pa.distance_to(pb) + 0.03), site.shade(BuildingParts.CUT_WOOD * 0.8, 0.15), Basis.looking_at(pb - pa) * Basis(Vector3.BACK, 0.4))
	site.solid(stocks * Vector3(0, 0.6, 0), Vector3(1.9, 1.5, LONG), stocks.basis)
	# Pitch pot over a dead fire.
	var pot: Vector3 = _on(site, place, -5.2, 0.6).origin
	site.near.disc(pot + Vector3.UP * 0.04 - site.origin, Vector3.UP, 0.55, 9, ASH)
	site.near.stick(pot + Vector3.UP * 0.25 - site.origin, pot + Vector3.UP * 0.62 - site.origin, 0.22, 0.27, 9, IRON)


static func _mason(site: SiteSketch, place: Transform3D) -> void:
	for i: int in 7:
		var spot: Transform3D = _on(site, place, -3.2 + (i % 4) * 1.45, 0.6 + int(i / 4.0) * 1.5, site.rng.randf_range(-0.2, 0.2))
		var size := Vector3(site.rng.randf_range(0.7, 1.05), site.rng.randf_range(0.45, 0.65), site.rng.randf_range(0.5, 0.75))
		site.block(spot * Vector3(0, size.y * 0.5 - 0.05, 0), size, site.shade(BLOCK, 0.12), spot.basis)
		site.solid(spot * Vector3(0, size.y * 0.5, 0), size, spot.basis)
		if i % 3 == 0:
			site.block(spot * Vector3(0.05, size.y * 1.4, 0), size * 0.85, site.shade(BLOCK, 0.12), spot.basis * Basis(Vector3.UP, 0.2))
	# A drum and a capital, half finished, and chips all around.
	var drum: Vector3 = _on(site, place, 2.9, 1.4).origin
	site.base.cut_log(drum - site.origin, drum + Vector3.UP * 0.75 - site.origin, 0.38, BLOCK, BLOCK, 12)
	site.base.stick(drum + Vector3.UP * 0.75 - site.origin, drum + Vector3.UP * 1.05 - site.origin, 0.32, 0.55, 8, BLOCK)
	site.solid(drum + Vector3.UP * 0.4, Vector3(0.9, 1.0, 0.9))
	for i: int in 22:
		var chip: Transform3D = _on(site, place, site.rng.randf_range(-3.8, 3.6), site.rng.randf_range(-0.8, 3.4))
		site.near.box(chip.origin + Vector3.UP * 0.03 - site.origin, Vector3.ONE * site.rng.randf_range(0.06, 0.16), site.shade(BLOCK, 0.2), Basis(Vector3.UP, i) * Basis(Vector3.RIGHT, i * 0.7))
	_on_tripod(site, _on(site, place, 0.2, 4.6))


## Three poles and a pulley to lift a stone.
static func _on_tripod(site: SiteSketch, place: Transform3D) -> void:
	var top: Vector3 = place * Vector3(0, 3.4, 0)
	for i: int in 3:
		var foot: Vector3 = place * (Basis(Vector3.UP, TAU * i / 3.0) * Vector3(0, -0.2, 1.35))
		site.pile(foot, top, 0.075, site.shade(BuildingParts.OLD_LOG))
	site.near.stick(top - site.origin, place * Vector3(0, 1.05, 0) - site.origin, 0.02, 0.02, 4, ROPE)
	site.block(place * Vector3(0, 0.75, 0), Vector3(0.85, 0.55, 0.6), site.shade(BLOCK, 0.1), place.basis)
	site.solid(place * Vector3(0, 1.0, 0), Vector3(1.4, 2.4, 1.4), place.basis)


## Round tower of rough stone, built into the slope so that it is filled from
## above and drawn from below.
static func _lime_kiln(site: SiteSketch, place: Transform3D) -> void:
	var foot: Vector3 = place.origin
	site.base.stick(foot - Vector3.UP * 2.0 - site.origin, foot + Vector3.UP * 3.9 - site.origin, 2.75, 2.15, 14, YardParts.DRY_STONE)
	site.base.disc(foot + Vector3.UP * 3.6 - site.origin, Vector3.UP, 1.6, 14, Color(0.62, 0.60, 0.55, 1.0))
	for i: int in 14:
		var turn := Basis(Vector3.UP, TAU * i / 14.0)
		site.block(foot + turn * Vector3(0, 3.95, 1.9), Vector3(0.9, 0.36, 0.55), site.shade(YardParts.DRY_STONE, 0.2), turn)
	var mouth: Vector3 = place * Vector3(0, 0.75, 2.45)
	site.block(mouth, Vector3(1.2, 1.7, 0.6), ASH, place.basis)
	for i: int in 7:
		var angle: float = PI * (i + 0.5) / 7.0
		site.block(mouth + place.basis * Vector3(cos(angle) * 0.75, 0.55 + sin(angle) * 0.65, 0.12), Vector3(0.36, 0.42, 0.7), site.shade(TownParts.STONE, 0.15), place.basis * Basis(Vector3.BACK, angle - PI * 0.5))
	site.solid(foot + Vector3.UP * 1.2, Vector3(4.4, 5.6, 4.4))
	# Quicklime, limestone and wood in heaps.
	for heap: Array in [[Vector2(3.6, 2.6), Color(0.66, 0.64, 0.59, 1.0)], [Vector2(-3.8, 2.4), YardParts.DRY_STONE * 1.3]]:
		var at: Vector3 = _on(site, place, (heap[0] as Vector2).x, (heap[0] as Vector2).y).origin
		site.base.stick(at - Vector3.UP * 0.3 - site.origin, at + Vector3.UP * 0.75 - site.origin, 1.45, 0.25, 9, heap[1])
		site.solid(at + Vector3.UP * 0.2, Vector3(1.5, 1.0, 1.5))
	StreetProps.firewood(site.near, site.local(_on(site, place, 0.3, 6.2)), site.rng, 3.0, 6)
	site.solid(_on(site, place, 0.3, 6.2).origin + Vector3.UP * 0.4, Vector3(3.0, 1.1, 0.7), place.basis)


## Barrow planks down into the clay pit and heaps of clay beside it.
static func _brick_yard(site: SiteSketch) -> void:
	var a: Vector3 = site.ground(Vector2(-341, 31), 0.08)
	var b: Vector3 = site.ground(Vector2(-349, 33.5), 0.10)
	site.block((a + b) * 0.5 + Vector3.UP * 0.15, Vector3(0.5, 0.07, a.distance_to(b)), site.shade(BuildingParts.OLD_LOG), Basis.looking_at(b - a))
	for spot: Vector2 in [Vector2(-342, 26), Vector2(-339, 28.5)]:
		var at: Vector3 = site.ground(spot)
		site.base.stick(at - Vector3.UP * 0.3 - site.origin, at + Vector3.UP * 0.8 - site.origin, 1.5, 0.3, 9, Color(0.27, 0.17, 0.095, 1.0))
		site.solid(at + Vector3.UP * 0.2, Vector3(1.6, 1.0, 1.6))
