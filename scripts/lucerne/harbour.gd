class_name Harbour
extends RefCounted
## Where goods change between boat and cart: a jetty to walk out on, moored
## barges and small boats, a hoist on the quay, goods on the yard. The
## warehouse is in trade_sites.gd, the stage of the player's boat in market.gd.

const LEVEL: float = LucerneShape.LEVEL
const JETTY: Array[Vector2] = [Vector2(64.9, 65.6), Vector2(64.6, 62.0), Vector2(64.0, 56.5), Vector2(62.0, 40.5)]
const WIDE: float = 2.7
const DECK: float = 0.80               ## height of the deck over the water
const HEAD := Vector2(6.2, 3.6)        ## platform at the end
const HOIST := Vector2(51.6, 62.6)
## x, z, direction in degrees, length, load (0 = empty, 1 = barrels, 2 = sacks, 3 = wood).
const BARGES: Array[Array] = [[Vector2(65.7, 53.4), 6.5, 8.4, 1], [Vector2(60.9, 49.6), 6.5, 9.0, 2], [Vector2(-55.3, -44.6), 9.0, 7.0, 3]]
const SMALL_BOATS: Array[Vector3] = [Vector3(65.4, 45.2, 20), Vector3(64.9, -55.0, -8), Vector3(69.8, -56.5, -4)]
const ROPE := Color(0.330, 0.250, 0.135, 0.0)


static func plan(hand_out: Callable) -> void:
	hand_out.call(JETTY[2], _jetty)
	hand_out.call(HOIST, _hoist)
	hand_out.call(Vector2(66, 72), _goods)
	for barge: Array in BARGES:
		hand_out.call(barge[0], _barge.bind(barge))
	for boat: Vector3 in SMALL_BOATS:
		hand_out.call(Vector2(boat.x, boat.y), _small_boat.bind(boat))


static func _jetty(site: SiteSketch) -> void:
	var quay: float = LEVEL + GroundsPlan.quay_top(JETTY[0].x, JETTY[0].y) + 0.12
	var tops: Array[float] = [quay, quay, LEVEL + DECK, LEVEL + DECK]
	for part: int in 3:
		var a := Vector3(JETTY[part].x, tops[part], JETTY[part].y)
		var b := Vector3(JETTY[part + 1].x, tops[part + 1], JETTY[part + 1].y)
		_deck(site, a, b, WIDE, 0.12)
	var land := Vector3(JETTY[0].x - JETTY[1].x, 0, JETTY[0].y - JETTY[1].y).normalized()
	var start := Vector3(JETTY[0].x, quay, JETTY[0].y)
	var side_way: Vector3 = land.cross(Vector3.UP)
	for way: Array in [[start, land, WIDE], [start - land * 1.4 + side_way * WIDE * 0.5, side_way, 2.8], [start - land * 1.4 - side_way * WIDE * 0.5, -side_way, 2.8]]:
		var ramp: Array = CoveredBridge.ramp_down(way[0], way[1], way[2])
		site.solid((ramp[0] as Transform3D).origin, ramp[1], (ramp[0] as Transform3D).basis)
	var end := Vector3(JETTY[3].x, LEVEL + DECK + 0.01, JETTY[3].y)
	var out: Vector3 = Vector3(JETTY[3].x - JETTY[2].x, 0, JETTY[3].y - JETTY[2].y).normalized()
	_deck(site, end - out * 0.4, end + out * (HEAD.y - 0.4), HEAD.x, 0.0)


static func _deck(site: SiteSketch, a: Vector3, b: Vector3, wide: float, longer: float) -> void:
	var turn := Basis.looking_at(b - a)
	var long: float = a.distance_to(b)
	var boards: int = int(long / 0.27)
	for i: int in boards:
		var size := Vector3(wide + site.rng.randf_range(-0.05, 0.22), 0.08, long / boards - 0.02)
		site.block(a.lerp(b, (i + 0.5) / boards) - turn.y * 0.05 + turn.x * site.rng.randf_range(-0.05, 0.05), size, site.shade(BuildingParts.OLD_LOG, 0.25), turn * Basis(Vector3.UP, site.rng.randf_range(-0.012, 0.012)))
	for side: float in [-0.42, 0.42]:
		site.block((a + b) * 0.5 - turn.y * 0.2 + turn.x * side * wide, Vector3(0.2, 0.22, long), BuildingParts.OLD_LOG * 0.75, turn)
	site.solid((a + b) * 0.5 - turn.y * 0.16, Vector3(wide, 0.3, long + longer), turn)
	var rows: int = maxi(roundi(long / 3.2), 1)
	for i: int in rows + 1:
		var at: Vector3 = a.lerp(b, clampf(float(i) / rows, 0.05, 0.95))
		var high: bool = i % 2 == 1
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = at + turn.x * side * (wide * 0.5 + 0.13)
			site.pile(Vector3(p.x, minf(site.shape.height_at(p.x, p.z) - 0.4, LEVEL - 0.6), p.z), p + Vector3.UP * (0.75 if high else 0.12), 0.13, site.shade(BuildingParts.OLD_LOG * 0.8, 0.2))
			if high:
				site.solid(p + Vector3.UP * 0.3, Vector3(0.24, 1.0, 0.24))


static func _barge(site: SiteSketch, barge: Array) -> void:
	var at := Vector3((barge[0] as Vector2).x, LEVEL + 0.18, (barge[0] as Vector2).y)
	var turn := Basis(Vector3.UP, deg_to_rad(barge[1]))
	var long: float = barge[2]
	BoatShape.draw(site.base, at - site.origin, turn, Vector3(2.0, 0.8, long), site.rng)
	site.solid(at, Vector3(1.9, 1.0, long - 0.4), turn)
	for k: int in 3:
		var spot := site.local(Transform3D(turn * Basis(Vector3.UP, 0.15 * k), at + turn * Vector3(0.05, 0.02, -1.5 + k * 1.35)))
		match barge[3]:
			1: StreetProps.barrel(site.near, spot, site.rng)
			2: StreetProps.sacks(site.near, spot, site.rng)
			3: StreetProps.firewood(site.near, spot, site.rng, 1.2, 4)
	# Ropes from bow and stern towards the nearest posts.
	for end: float in [-0.44, 0.44]:
		var from: Vector3 = at + turn * Vector3(0, 0.72, end * long)
		var side: float = signf((JETTY[2].x + JETTY[3].x) * 0.5 - at.x) if at.x > 0.0 else -1.0
		site.near.stick(from - site.origin, from + turn * Vector3(side * 0.95, 0.35, end * -1.2) - site.origin, 0.02, 0.02, 4, ROPE)


static func _small_boat(site: SiteSketch, boat: Vector3) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(boat.z))
	var at := Vector3(boat.x, LEVEL + 0.13, boat.y)
	BoatShape.draw(site.base, at - site.origin, turn, Vector3(1.3, 0.52, 4.4), site.rng)
	site.solid(at, Vector3(1.2, 0.8, 4.1), turn)
	StreetProps.basket(site.near, site.local(Transform3D(turn, at + turn * Vector3(0, 0.03, 0.9))), site.rng)


## A turning post with an arm, a pulley and a drum with handles.
static func _hoist(site: SiteSketch, foot := Vector3(HOIST.x, LEVEL + GroundsPlan.quay_top(HOIST.x, HOIST.y), HOIST.y), facing: float = PI + 0.35) -> void:
	var turn := Basis(Vector3.UP, facing)
	var wood: Color = BuildingParts.LOG * 0.95
	site.block(foot + Vector3.UP * 0.12, Vector3(1.5, 0.3, 1.5), TownParts.STONE, turn)
	site.block(foot + Vector3.UP * 2.1, Vector3(0.30, 4.2, 0.30), wood, turn)
	var tip: Vector3 = foot + turn * Vector3(0, 4.35, 3.1)
	for beam: Array in [[Vector3(0, 3.9, -0.9), Vector3(0, 4.4, 3.3), 0.22], [Vector3(0, 1.9, 0.1), Vector3(0, 4.05, 1.9), 0.17]]:
		var a: Vector3 = foot + turn * (beam[0] as Vector3)
		var b: Vector3 = foot + turn * (beam[1] as Vector3)
		site.block((a + b) * 0.5, Vector3(beam[2], beam[2], a.distance_to(b)), wood, Basis.looking_at(b - a))
	StreetProps.wheel(site.near, tip - Vector3.UP * 0.25 - site.origin, turn.x, 0.2)
	site.near.stick(tip - Vector3.UP * 0.3 - site.origin, tip - Vector3.UP * 2.6 - site.origin, 0.022, 0.022, 4, ROPE)
	StreetProps.barrel(site.near, site.local(Transform3D(turn, tip - Vector3.UP * 3.5)), site.rng)
	var drum: Vector3 = foot + turn * Vector3(0, 1.05, -0.38)
	site.base.cut_log(drum - turn.x * 0.55 - site.origin, drum + turn.x * 0.55 - site.origin, 0.17, wood, BuildingParts.CUT_WOOD, 9)
	for side: float in [-0.62, 0.62]:
		for angle: float in [0.3, 0.3 + PI * 0.5]:
			var arm: Vector3 = turn * (Basis(Vector3.RIGHT, angle) * Vector3(0, 0.55, 0))
			site.near.stick(drum + turn.x * side - arm - site.origin, drum + turn.x * side + arm - site.origin, 0.03, 0.03, 5, BuildingParts.OLD_LOG)
	site.near.stick(drum - site.origin, foot + turn * Vector3(0, 4.0, -0.5) - site.origin, 0.022, 0.022, 4, ROPE)
	site.solid(foot + Vector3.UP * 1.0, Vector3(1.3, 2.4, 1.3), turn)


## Wine, salt, bales and boards that came by boat or wait for one.
static func _goods(site: SiteSketch) -> void:
	for i: int in 6:
		var at: Vector3 = site.ground(Vector2(76.0 + (i % 3) * 0.95, 68.6 + int(i / 3.0) * 1.05))
		StreetProps.barrel(site.near, site.local(Transform3D(Basis(Vector3.UP, i), at)), site.rng, 1.1)
	site.solid(site.ground(Vector2(76.95, 69.1), 0.5), Vector3(2.8, 1.1, 1.9))
	for i: int in 3:
		var at: Vector3 = site.ground(Vector2(61.6 + i * 1.15, 75.8))
		StreetProps.sacks(site.near, site.local(Transform3D(Basis(Vector3.UP, i * 1.9), at)), site.rng)
		StreetProps.crate(site.near, site.local(Transform3D(Basis(Vector3.UP, i * 0.3), site.ground(Vector2(61.6 + i * 1.15, 76.8)))), site.rng)
	site.solid(site.ground(Vector2(62.75, 76.3), 0.35), Vector3(3.6, 0.9, 1.8))
	TradeSites._boards(site, Transform3D(Basis(Vector3.UP, 1.45), site.ground(Vector2(79.0, 73.6))))
