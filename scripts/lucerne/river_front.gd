class_name RiverFront
extends RefCounted
## Draws what holds the bank of the river and what people keep there: walls
## of stone, planks behind piles, steps for washing, slips with boats.

const Edge := GroundsPlan.Edge
const LEVEL: float = LucerneShape.LEVEL
const FACE: float = -1.3              ## the wall stands this far out in the water
const PIECE: int = 6                  ## metres of bank drawn as one piece of work
const LEAN: float = 0.17               ## the quay falls this much towards the land
const DEEP: float = 2.2               ## walls go down this far below the water
const WET_STONE := Color(0.225, 0.220, 0.185, 1.0)


## Hands out all work along both banks.
static func plan(shape: LucerneShape, hand_out: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1333
	for south: bool in [false, true]:
		var shore: ShoreLine = shape.shore(south)
		for stretch: ShoreLine.Stretch in shore.stretches:
			var middle: Vector2 = shore.points[(stretch.from + stretch.to) >> 1]
			match stretch.edge:
				Edge.STEPS:
					hand_out.call(middle, _steps.bind(shore, stretch.from, stretch.to))
				Edge.SLIP:
					hand_out.call(middle, _slip.bind(shore, stretch.from, stretch.to))
				_:
					var i: int = stretch.from
					while i < stretch.to:
						var end: int = stretch.to if stretch.to - i < PIECE * 2 else i + PIECE
						hand_out.call(shore.points[i], (_stone if stretch.edge == Edge.STONE else _timber).bind(shore, i, end))
						if not _is_taken(shore.points[(i + end) >> 1]) and end - i >= 5:
							hand_out.call(shore.points[i], _things.bind(shore, i, end, rng.randi() % 9))
						i = end
					hand_out.call(middle, _ends.bind(shore, stretch.from, stretch.to))


static func _is_taken(at: Vector2) -> bool:
	for spot: Vector3 in GroundsPlan.KEEP_CLEAR:
		if at.distance_to(Vector2(spot.x, spot.y)) < spot.z:
			return true
	return _is_bridge(at)


static func _is_bridge(at: Vector2) -> bool:
	for line: PackedVector2Array in [LucernePlan.KAPELLBRUECKE, LucernePlan.HOFBRUECKE, LucernePlan.SPREUERBRUECKE, LucernePlan.REUSSBRUECKE]:
		if minf(at.distance_to(line[0]), at.distance_to(line[-1])) < 11.0:
			return true
	return false


static func _top(shore: ShoreLine, i: int) -> float:
	return LEVEL + GroundsPlan.quay_top(shore.points[i].x, shore.points[i].y) + 0.05


static func _spot(shore: ShoreLine, i: int, away: float, y: float) -> Vector3:
	var at: Vector2 = shore.beside(i, away)
	return Vector3(at.x, y, at.y)


## Slabs or boards on top of the bank, with an uneven edge towards the land.
static func _cover(site: SiteSketch, shore: ShoreLine, i: int, wood: bool) -> void:
	var a: float = _top(shore, i)
	var b: float = _top(shore, i + 1)
	site.quad(_spot(shore, i, FACE, a - 0.09), _spot(shore, i + 1, FACE, b - 0.09), _spot(shore, i + 1, 0.9, b - 0.09), _spot(shore, i, 0.9, a - 0.09), Vector3.UP, YardParts.SOIL * 1.3)
	var turn := Basis.looking_at(_spot(shore, i + 1, 0.0, b) - _spot(shore, i, 0.0, a))
	if wood:
		for k: int in 4:
			var long: float = site.rng.randf_range(1.75, 2.3)
			var at: Vector3 = _spot(shore, i, FACE + long * 0.5 - 0.06, a).lerp(_spot(shore, i + 1, FACE + long * 0.5 - 0.06, b), (k + 0.5) / 4.0)
			site.block(at - Vector3.UP * 0.05, Vector3(long, 0.11, 0.235), site.shade(BuildingParts.OLD_LOG * 0.95, 0.25), turn * Basis(Vector3.UP, site.rng.randf_range(-0.02, 0.02)), MeshSketch.ALL_FACES - 4)
		return
	var away: float = FACE + 0.55
	while away < 0.55:
		var wide: float = site.rng.randf_range(0.5, 0.85)
		var at: Vector3 = (_spot(shore, i, away + wide * 0.5, a) + _spot(shore, i + 1, away + wide * 0.5, b)) * 0.5
		site.block(at + Vector3.UP * site.rng.randf_range(-0.10, -0.075), Vector3(wide - 0.03, 0.16, 0.97), site.shade(TownParts.STONE * 1.05, 0.2), turn * Basis(Vector3.UP, site.rng.randf_range(-0.05, 0.05)), MeshSketch.ALL_FACES - 4)
		away += wide


static func _solid(site: SiteSketch, shore: ShoreLine, from: int, to: int, out: float = FACE, inner: float = 0.9) -> void:
	var i: int = from
	while i < to:
		var end: int = mini(i + 3, to)
		var a: Vector3 = _spot(shore, i, (out + inner) * 0.5, _top(shore, i))
		var b: Vector3 = _spot(shore, end, (out + inner) * 0.5, _top(shore, end))
		# Leans towards the land, so that nobody stumbles over an edge there.
		var turn := Basis.looking_at(b - a)
		var land := Vector3(shore.inland[i].x, 0, shore.inland[i].y)
		turn = turn * Basis(Vector3.BACK, atan2(LEAN, inner - out) * -signf(turn.x.dot(land)))
		site.solid((a + b) * 0.5 - turn.y * (1.5 + LEAN * 0.5), Vector3(inner - out, 3.0, a.distance_to(b) + 0.15), turn)
		i = end


static func _stone(site: SiteSketch, shore: ShoreLine, from: int, to: int) -> void:
	for i: int in range(from, to):
		var a: Vector3 = _spot(shore, i, FACE, _top(shore, i))
		var b: Vector3 = _spot(shore, i + 1, FACE, _top(shore, i + 1))
		var out: Vector3 = _spot(shore, i, -5.0, a.y) - a
		var low_a: Vector3 = _spot(shore, i, FACE - 0.28, LEVEL - DEEP)
		var low_b: Vector3 = _spot(shore, i + 1, FACE - 0.28, LEVEL - DEEP)
		# The foot is dark and slimy from the water.
		var share: float = (LEVEL + 0.35 - low_a.y) / (a.y - low_a.y)
		site.quad(low_a, low_b, low_b.lerp(b, share), low_a.lerp(a, share), out, WET_STONE * 0.62)
		site.quad(low_a.lerp(a, share), low_b.lerp(b, share), b, a, out, TownParts.STONE)
		_cover(site, shore, i, false)
	# Large flat stones along the edge, each a little different.
	var walked: float = float(from)
	while walked < to - 0.3:
		var long: float = minf(site.rng.randf_range(0.8, 1.5), to - walked)
		var i: int = mini(int(walked + long * 0.5), to - 1)
		var part: float = walked + long * 0.5 - i
		var at: Vector3 = _spot(shore, i, FACE + 0.24, _top(shore, i)).lerp(_spot(shore, i + 1, FACE + 0.24, _top(shore, i + 1)), part)
		var along: Vector3 = _spot(shore, i + 1, 0.0, 0.0) - _spot(shore, i, 0.0, 0.0)
		site.block(at + Vector3.UP * site.rng.randf_range(-0.02, 0.05), Vector3(site.rng.randf_range(0.60, 0.72), 0.24, long - 0.03), site.shade(TownParts.STONE * 1.12, 0.16), Basis.looking_at(along) * Basis(Vector3.UP, site.rng.randf_range(-0.03, 0.03)), MeshSketch.ALL_FACES - 4)
		walked += long
	_solid(site, shore, from, to)


static func _timber(site: SiteSketch, shore: ShoreLine, from: int, to: int) -> void:
	for i: int in range(from, to):
		_cover(site, shore, i, true)
		var a: Vector3 = _spot(shore, i, FACE + 0.12, 0.0)
		var b: Vector3 = _spot(shore, i + 1, FACE + 0.12, 0.0)
		var turn := Basis.looking_at(b - a)
		var top: float = (_top(shore, i) + _top(shore, i + 1)) * 0.5
		var y: float = top - 0.10
		for row: int in 7:
			var high: float = site.rng.randf_range(0.25, 0.33)
			var tone: Color = site.shade(BuildingParts.OLD_LOG * (0.95 if y > LEVEL + 0.3 else 0.5), 0.22)
			site.block((a + b) * 0.5 + Vector3.UP * (y - high * 0.5), Vector3(0.09, high - 0.015, a.distance_to(b) + 0.06), tone, turn * Basis(Vector3.RIGHT, site.rng.randf_range(-0.012, 0.012)), 3 if row > 0 else 11)
			y -= high
	var walked: float = float(from) + 0.2
	while walked < to:
		var i: int = mini(int(walked), to - 1)
		var at: Vector3 = _spot(shore, i, FACE - 0.09, 0.0).lerp(_spot(shore, i + 1, FACE - 0.09, 0.0), walked - i)
		var high: float = _top(shore, i) + (site.rng.randf_range(0.0, 0.16) if site.rng.randf() < 0.7 else site.rng.randf_range(0.4, 0.75))
		site.pile(Vector3(at.x, LEVEL - DEEP, at.z), Vector3(at.x + site.rng.randf_range(-0.07, 0.07), high, at.z + site.rng.randf_range(-0.07, 0.07)), site.rng.randf_range(0.12, 0.18), site.shade(BuildingParts.OLD_LOG * 0.75, 0.2))
		walked += site.rng.randf_range(0.95, 1.55)
	_solid(site, shore, from, to)


## Side walls where the bank steps back for a slip or for stairs.
static func _ends(site: SiteSketch, shore: ShoreLine, from: int, to: int) -> void:
	for end: int in [from, to]:
		var along: Vector3 = _spot(shore, mini(end + 1, shore.points.size() - 1), 0.0, 0.0) - _spot(shore, maxi(end - 1, 0), 0.0, 0.0)
		var out: Vector3 = along.normalized() * (1.0 if end == to else -1.0)
		var top: float = _top(shore, end)
		var a: Vector3 = _spot(shore, end, FACE - 0.05, top + 0.05)
		var b: Vector3 = _spot(shore, end, 1.0, top + 0.05)
		site.block((a + b) * 0.5 - Vector3.UP * 1.25 - out * 0.2, Vector3(0.42, 2.6, a.distance_to(b)), site.shade(TownParts.STONE, 0.08), Basis.looking_at(b - a), MeshSketch.ALL_FACES - 4)
		site.solid((a + b) * 0.5 - Vector3.UP * 1.5 - out * 0.2, Vector3(0.42, 3.0, a.distance_to(b)), Basis.looking_at(b - a))


## Stairs down to the water with a flat stone to kneel on for washing.
static func _steps(site: SiteSketch, shore: ShoreLine, from: int, to: int) -> void:
	var middle: int = (from + to) >> 1
	var a: Vector3 = _spot(shore, from, 0.0, 0.0)
	var b: Vector3 = _spot(shore, to, 0.0, 0.0)
	var wide: float = a.distance_to(b) - 0.3
	var land := Vector3(shore.inland[middle].x, 0, shore.inland[middle].y)
	var turn := Basis(Vector3.UP, atan2(land.x, land.z))
	var top: float = _top(shore, middle)
	var place := Transform3D(turn, (a + b) * 0.5)
	var count: int = roundi((top - LEVEL - 0.14) / 0.2)
	for i: int in range(from, to):
		_cover(site, shore, i, false)
	const RUN: float = 0.36
	for i: int in count:
		var y: float = top - i * (top - LEVEL - 0.14) / count
		var z: float = 0.2 - i * RUN
		for k: int in 3:
			site.block(place * Vector3((k - 1) * wide / 3.0, y - 0.6, z - RUN * 0.5), Vector3(wide / 3.0 - 0.02, 1.2, RUN + 0.04), site.shade(TownParts.STONE * (1.0 - 0.04 * i), 0.13), turn, MeshSketch.ALL_FACES - 4)
	var foot: float = 0.2 - count * RUN
	site.block(place * Vector3(0, LEVEL - 0.75, foot - 0.75), Vector3(wide, 1.7, 1.5), WET_STONE * 0.8, turn)
	site.solid(place * Vector3(0, LEVEL - 0.75, foot - 0.75), Vector3(wide, 1.75, 1.5), turn)
	var slope: float = atan2(top - LEVEL - 0.14, count * RUN)
	site.solid(place * Vector3(0, (top + LEVEL + 0.14) * 0.5 - 0.15 / cos(slope), 0.2 - count * RUN * 0.5), Vector3(wide, 0.3, count * RUN / cos(slope) + 0.1), turn * Basis(Vector3.RIGHT, -slope))
	# Steps under water on both sides, so nobody is caught in the shallows.
	for side: float in [-1.0, 1.0]:
		site.solid(place * Vector3(side * (wide * 0.5 + 0.72), LEVEL - 0.50, foot - 0.75), Vector3(1.75, 0.3, 4.0), turn * Basis(Vector3.BACK, side * -0.52))
		for i: int in 3:
			site.block(place * Vector3(side * (wide * 0.5 + 0.25 + i * 0.5), LEVEL - 0.65 - i * 0.28, foot - 0.75), Vector3(0.52, 1.0, 3.6), site.shade(WET_STONE * 0.7, 0.12), turn, MeshSketch.ALL_FACES - 4)
	# Washing board, basket and a bucket.
	site.near.box(place * Vector3(wide * 0.22, LEVEL + 0.32, foot - 1.0) - site.origin, Vector3(0.55, 0.07, 1.0), site.shade(BuildingParts.PLANK), turn * Basis(Vector3.RIGHT, -0.3))
	StreetProps.basket(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(-wide * 0.28, LEVEL + 0.12, foot - 0.45))), site.rng)
	for x: float in [-1.0, 1.0]:
		var post: Vector3 = place * Vector3(x * wide * 0.46, LEVEL + 0.1, foot - 1.35)
		site.pile(post - Vector3.UP * 1.8, post + Vector3.UP * 0.95, 0.12, site.shade(BuildingParts.OLD_LOG * 0.8))


## Gravel where boats are pulled ashore on rollers.
static func _slip(site: SiteSketch, shore: ShoreLine, from: int, to: int) -> void:
	# The lane crosses the wet gravel on boards.
	for i: int in range(from, to):
		for row: int in 3:
			var away: float = GroundsPlan.RIVER_LANE_AWAY + (row - 1) * 0.36
			var a: Vector2 = shore.beside(i, away)
			var b: Vector2 = shore.beside(i + 1, away)
			var begin: Vector3 = site.ground(a, 0.045)
			var end: Vector3 = site.ground(b, 0.045)
			site.block((begin + end) * 0.5, Vector3(0.33, 0.07, begin.distance_to(end) + 0.02), site.shade(BuildingParts.OLD_LOG, 0.2 if i % 3 == 0 else 0.08), Basis.looking_at(end - begin))
	var rng: RandomNumberGenerator = site.rng
	var i: int = from + 3
	while i < to - 2:
		var land := Vector3(shore.inland[i].x, 0, shore.inland[i].y)
		var at: Vector2 = shore.beside(i, rng.randf_range(-1.0, -0.6))
		var high: float = site.shape.height_at(at.x, at.y)
		var slope: float = atan2(site.shape.height_at(at.x + land.x, at.y + land.z) - site.shape.height_at(at.x - land.x, at.y - land.z), 2.0)
		var turn := Basis(Vector3.UP, atan2(land.x, land.z) + rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, -slope)
		var size := Vector3(1.35, 0.55, rng.randf_range(4.2, 5.0))
		BoatShape.draw(site.base, Vector3(at.x, high + 0.34, at.y) - site.origin, turn, size, rng)
		site.solid(Vector3(at.x, high + 0.35, at.y), Vector3(1.3, 0.9, size.z - 0.5), turn)
		for z: float in [-1.3, 0.2, 1.5]:
			site.pile(Vector3(at.x, high + 0.1, at.y) + turn * Vector3(-0.95, 0, z), Vector3(at.x, high + 0.1, at.y) + turn * Vector3(0.95, 0, z), 0.09, site.shade(BuildingParts.OLD_LOG))
		i += rng.randi_range(4, 5)
	var net_at: int = to - 1
	_net(site, shore.beside(net_at, 5.6), shore.beside(maxi(net_at - 4, from), 5.6))


## Fishing net hung up to dry between poles.
static func _net(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var last := Vector3.INF
	for i: int in 3:
		var foot: Vector3 = site.ground(from.lerp(to, i / 2.0))
		var top: Vector3 = foot + Vector3(site.rng.randf_range(-0.1, 0.1), 1.95, site.rng.randf_range(-0.1, 0.1))
		site.post(foot - Vector3.UP * 0.3, top, 0.055, site.shade(BuildingParts.OLD_LOG))
		if last != Vector3.INF:
			var twine := Color(0.220, 0.165, 0.095, 0.0)
			var feet: Vector3 = Vector3.UP * 1.45
			for k: int in 11:
				var t: float = k / 10.0
				var sag: float = 0.28 * sin(PI * t)
				var a: Vector3 = last.lerp(top, t) - Vector3.UP * sag * 0.6
				var b: Vector3 = last.lerp(top, clampf(t + 0.13, 0.0, 1.0)) - feet + Vector3.UP * sag
				var c: Vector3 = last.lerp(top, clampf(t - 0.13, 0.0, 1.0)) - feet + Vector3.UP * sag
				for end: Vector3 in [b, c]:
					site.near.stick(a - site.origin, end - site.origin, 0.007, 0.007, 3, twine)
			for row: int in 5:
				var down: Vector3 = Vector3.UP * (0.15 + row * 0.3)
				site.near.stick(last - down - site.origin, last.lerp(top, 0.5) - down - Vector3.UP * 0.12 - site.origin, 0.007, 0.007, 3, twine)
				site.near.stick(last.lerp(top, 0.5) - down - Vector3.UP * 0.12 - site.origin, top - down - site.origin, 0.007, 0.007, 3, twine)
		last = top


## What stands at the edge; three metres beside it stay free for walkers.
static func _things(site: SiteSketch, shore: ShoreLine, from: int, to: int, what: int) -> void:
	var rng: RandomNumberGenerator = site.rng
	var i: int = (from + to) >> 1
	var land := Vector3(shore.inland[i].x, 0, shore.inland[i].y)
	var facing: float = atan2(land.x, land.z)
	var top: float = _top(shore, i)
	var place := func(k: int, away: float, turned: float = 0.0) -> Transform3D:
		return site.local(Transform3D(Basis(Vector3.UP, facing + turned), _spot(shore, clampi(i + k, from, to), away, top)))
	# A post for ropes nearly everywhere.
	var post: Vector3 = _spot(shore, from + 1, FACE + 0.35, top)
	site.pile(post - Vector3.UP * 0.5, post + Vector3.UP * 0.75, 0.13, site.shade(BuildingParts.OLD_LOG))
	if what in [0, 1, 2]:
		# A barge lies along the bank, roped to the post.
		var along: Vector3 = _spot(shore, to, 0, 0) - _spot(shore, from, 0, 0)
		var at: Vector3 = _spot(shore, i, FACE - 2.55, LEVEL + 0.20)
		var turn: Basis = Basis.looking_at(along) * Basis(Vector3.UP, rng.randf_range(-0.05, 0.05))
		var size := Vector3(1.9, 0.75, rng.randf_range(6.6, 8.2))
		BoatShape.draw(site.base, at - site.origin, turn, size, rng)
		site.solid(at, Vector3(1.8, 1.0, size.z - 0.4), turn)
		site.near.stick(post + Vector3.UP * 0.6 - site.origin, at + turn * Vector3(0, 0.7, size.z * 0.46) - site.origin, 0.022, 0.022, 4, Color(0.30, 0.23, 0.13, 0.0))
		if what == 1:
			StreetProps.firewood(site.near, site.local(Transform3D(turn, at + Vector3.UP * 0.02)), rng, 1.3, 4)
		elif what == 2:
			for k: int in 3:
				StreetProps.barrel(site.near, site.local(Transform3D(turn, at + turn * Vector3(0.1, 0.0, -1.3 + k * 1.0))), rng)
	match what:
		3:
			StreetProps.firewood(site.near, place.call(1, -0.55), rng, 3.2, 7)
			site.solid(_spot(shore, i + 1, -0.55, top + 0.5), Vector3(3.2, 1.2, 0.7), Basis(Vector3.UP, facing))
		4, 1:
			for k: int in 3:
				StreetProps.barrel(site.near, place.call(k, -0.5 - 0.15 * (k % 2)), rng)
			site.solid(_spot(shore, i + 1, -0.55, top + 0.5), Vector3(2.7, 1.1, 0.8), Basis(Vector3.UP, facing))
		5:
			StreetProps.crate(site.near, place.call(0, -0.5), rng)
			StreetProps.crate(site.near, place.call(1, -0.6, 0.3), rng)
			StreetProps.sacks(site.near, place.call(2, -0.5), rng)
			site.solid(_spot(shore, i + 1, -0.55, top + 0.3), Vector3(2.9, 0.9, 0.8), Basis(Vector3.UP, facing))
		6:
			_net(site, shore.beside(from + 1, -0.75), shore.beside(to - 1, -0.75))
			site.solid(_spot(shore, i, -0.75, top + 0.9), Vector3(to - from - 2.0, 1.9, 0.12), Basis(Vector3.UP, facing))
		7:
			YardParts.timber_stack(site, shore.beside(i, 0.0), facing + PI * 0.5, 4.2)
		_:
			StreetProps.basket(site.near, place.call(1, -0.6), rng)


## Tanners' yard: vats in the ground and hides stretched on frames.
static func tannery(site: SiteSketch, shore: ShoreLine, from: int, to: int) -> void:
	var i: int = from
	while i < to:
		var land := Vector3(shore.inland[i].x, 0, shore.inland[i].y)
		var turn := Basis(Vector3.UP, atan2(land.x, land.z) + site.rng.randf_range(-0.1, 0.1))
		var foot: Vector3 = site.ground(shore.beside(i, 6.4))
		if (i - from) % 8 < 4:
			for k: int in 2:
				tan_vat(site, foot + turn * Vector3(0, 0, k * 2.1), turn)
		else:
			stretched_hide(site, foot, turn)
		i += 4


static func tan_vat(site: SiteSketch, vat: Vector3, turn: Basis) -> void:
	TownParts.prism(site.base, vat - Vector3.UP * 0.3 - site.origin, 0.86, 0.95, 10, site.shade(BuildingParts.OLD_LOG))
	site.base.disc(vat + Vector3.UP * 0.5 - site.origin, Vector3.UP, 0.82, 10, Color(0.085, 0.040, 0.016, 0.7))
	site.solid(vat + Vector3.UP * 0.2, Vector3(1.5, 0.95, 1.5), turn)


static func stretched_hide(site: SiteSketch, foot: Vector3, turn: Basis) -> void:
	for x: float in [-0.95, 0.95]:
		site.post(foot + turn * Vector3(x, -0.3, 0), foot + turn * Vector3(x, 2.15, 0), 0.055, BuildingParts.OLD_LOG)
	for y: float in [0.35, 2.05]:
		site.post(foot + turn * Vector3(-1.1, y, 0), foot + turn * Vector3(1.1, y, 0), 0.045, BuildingParts.OLD_LOG)
	var hide: Color = site.shade(Color(0.410, 0.270, 0.140, 0.35), 0.35)
	var outline: Array[Vector2] = [Vector2(-0.72, 0.55), Vector2(-0.45, 1.15), Vector2(-0.80, 1.80), Vector2(-0.1, 1.92), Vector2(0.75, 1.82), Vector2(0.50, 1.2), Vector2(0.78, 0.60), Vector2(0.0, 0.48)]
	var normal: Vector3 = turn.z
	for k: int in outline.size():
		var a: Vector3 = foot + turn * Vector3(outline[k].x, outline[k].y, 0) - site.origin
		var b: Vector3 = foot + turn * Vector3(outline[(k + 1) % 8].x, outline[(k + 1) % 8].y, 0) - site.origin
		var c: Vector3 = foot + turn * Vector3(0, 1.2, 0.05) - site.origin
		site.near.triangle(a, b, c, [-normal, -normal, -normal], [hide, hide, hide])
		site.near.triangle(b, a, c, [normal, normal, normal], [hide, hide, hide])
	site.solid(foot + Vector3.UP, Vector3(2.0, 2.2, 0.15), turn)


## Stone foot of a house that stands with its back in the water.
static func house_foot(site: SiteSketch, house: Dictionary) -> void:
	var turn := Basis(Vector3.UP, house.facing)
	var out := Vector2(turn.z.x, turn.z.z)
	var size: Vector2 = house.size
	var street: float = site.shape.height_at((house.at + out * (size.y * 0.5 + 0.4)).x, (house.at + out * (size.y * 0.5 + 0.4)).y)
	var low: float = LEVEL - 2.4
	var long: float = size.y * 0.62
	var middle: Vector3 = Vector3(house.at.x, (low + street) * 0.5, house.at.y) - turn.z * (size.y * 0.5 - long * 0.5 + 0.16)
	site.block(middle, Vector3(size.x + 0.02, street - low + 0.1, long), TownParts.STONE, turn, MeshSketch.ALL_FACES - 4)
	site.solid(middle, Vector3(size.x, street - low, long), turn)
	# Slimy stones at the water, and beams that prop the back wall.
	var back: Vector3 = Vector3(house.at.x, 0, house.at.y) - turn.z * (size.y * 0.5 + 0.22)
	site.block(back + Vector3.UP * (LEVEL - 0.6), Vector3(size.x + 0.25, 1.9, 0.5), WET_STONE * 0.62, turn, MeshSketch.ALL_FACES - 4)
	for x: float in [-0.38, 0.0, 0.38]:
		var foot: Vector3 = back + turn.x * x * size.x - turn.z * 0.2
		site.pile(foot + Vector3.UP * low, foot + Vector3.UP * (street + 0.3), 0.15, site.shade(BuildingParts.OLD_LOG * 0.7))


## Wall down to the water with battlements.
static func lake_wall(site: SiteSketch, line: PackedVector2Array) -> void:
	for i: int in line.size() - 1:
		var feet: PackedVector3Array = YardParts.on_ground(site, line[i], line[i + 1], 3.0)
		var high: float = 0.0
		for k: int in feet.size():
			high = maxf(high, feet[k].y)
		for k: int in feet.size():
			feet[k].y = minf(feet[k].y, LEVEL + 1.5)
		var top: float = maxf(high, LEVEL + 1.6) + 4.0
		YardParts.wall(site, feet, top - feet[0].y, 1.3, TownParts.STONE, 0.0, false, 3.0)
		var along: Vector3 = feet[-1] - feet[0]
		var count: int = maxi(roundi(along.length() / 2.0), 1)
		for k: int in count:
			var at: Vector3 = feet[0].lerp(feet[-1], (k + 0.5) / count)
			site.block(Vector3(at.x, top + 0.4, at.z), Vector3(0.6, 0.9, along.length() / count - 0.75), site.shade(TownParts.STONE, 0.1), Basis.looking_at(Vector3(along.x, 0, along.z)))


static func shore_tower(site: SiteSketch, tower: Vector4) -> void:
	var foot := Vector3(tower.x, LEVEL - 2.6, tower.y)
	var high: float = tower.w + 2.6
	TownParts.prism(site.base, foot - site.origin, tower.z + 0.35, 4.0, 12, WET_STONE)
	TownParts.prism(site.base, foot - site.origin, tower.z, high, 12, TownParts.STONE)
	TownParts.prism(site.base, foot + Vector3.UP * (high - 1.9) - site.origin, tower.z + 0.35, 1.9, 12, BuildingParts.PLANK)
	TownParts.spire(site.base, foot + Vector3.UP * high - site.origin, tower.z + 0.95, 5.2, 12, TownParts.TILE)
	for i: int in 6:
		var face := Basis(Vector3.UP, TAU * (i + 0.5) / 6.0)
		site.block(foot + Vector3.UP * (high * 0.62) + face.z * tower.z * 0.97, Vector3(0.24, 1.0, 0.12), BuildingParts.DARK * 0.4, face)
		site.block(foot + Vector3.UP * (high - 0.95) + face.z * (tower.z + 0.32) * 0.98, Vector3(0.6, 0.6, 0.12), BuildingParts.DARK * 0.5, face)
	site.solid(foot + Vector3.UP * high * 0.5, Vector3(tower.z * 1.8, high, tower.z * 1.8))
	site.solid(foot + Vector3.UP * high * 0.5, Vector3(tower.z * 1.8, high, tower.z * 1.8), Basis(Vector3.UP, PI * 0.25))


## Piles rammed into the bed of the lake, close enough to stop a boat.
static func stockade(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var count: int = maxi(int(from.distance_to(to) / 0.62), 1)
	var last := Vector3.INF
	for i: int in count + 1:
		var at: Vector2 = from.lerp(to, float(i) / count)
		var bed: float = site.shape.height_at(at.x, at.y)
		var strong: bool = i % 7 == 0
		var high: float = LEVEL + (2.1 if strong else site.rng.randf_range(1.0, 1.65))
		var lean := Vector3(site.rng.randf_range(-0.12, 0.12), 0, site.rng.randf_range(-0.12, 0.12))
		site.pile(Vector3(at.x, maxf(bed - 0.4, LEVEL - 4.0), at.y), Vector3(at.x, high, at.y) + lean, 0.19 if strong else site.rng.randf_range(0.11, 0.15), site.shade(BuildingParts.OLD_LOG * 0.72, 0.2), 6)
		if strong:
			var here := Vector3(at.x, LEVEL + 0.75, at.y)
			if last != Vector3.INF:
				site.base.stick(last - site.origin, here - site.origin, 0.10, 0.10, 5, site.shade(BuildingParts.OLD_LOG * 0.8))
			last = here
	var along := Vector3(to.x - from.x, 0, to.y - from.y)
	site.solid(Vector3((from.x + to.x) * 0.5, LEVEL, (from.y + to.y) * 0.5), Vector3(0.35, 4.0, along.length()), Basis.looking_at(along))
