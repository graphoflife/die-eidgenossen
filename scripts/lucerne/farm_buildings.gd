class_name FarmBuildings
extends RefCounted
## Houses, barns and sheds outside the walls: log or board walls on a stone
## foot under a large roof of shingles or straw.

const SHINGLES := Color(0.235, 0.165, 0.105, 0.5)
const LOAM := Color(0.560, 0.450, 0.290, 1.0)


static func draw(site: SiteSketch, plan: Array) -> void:
	var what: FieldsPlan.Build = plan[0]
	var at: Vector2 = plan[1]
	var facing: float = deg_to_rad(float(plan[2])) + site.rng.randf_range(-0.05, 0.05)
	var size := Vector2(plan[3], plan[4])
	match what:
		FieldsPlan.Build.HOUSE:
			_house(site, _level(site, at, size, facing), size)
		FieldsPlan.Build.BARN:
			_barn(site, _level(site, at, size, facing), size)
		FieldsPlan.Build.SHED:
			shed(site, _level(site, at, size, facing), size)
		FieldsPlan.Build.HAY:
			_hay_store(site, _level(site, at, size, facing), size)
		FieldsPlan.Build.CROSS:
			YardParts.wayside_cross(site, at, facing)
		FieldsPlan.Build.CHAPEL:
			_chapel(site, _level(site, at, size, facing), size)
		FieldsPlan.Build.KILN:
			_kiln(site, _level(site, at, size, facing), size)


## The floor lies at the highest corner, the foot goes down to the lowest.
static func _level(site: SiteSketch, at: Vector2, size: Vector2, facing: float) -> Transform3D:
	var high: float = -INF
	for corner: Vector2 in LucernePlan.corners(at, size, facing):
		high = maxf(high, site.shape.height_at(corner.x, corner.y))
	return Transform3D(Basis(Vector3.UP, facing), Vector3(at.x, high + 0.12, at.y))


static func _foot(site: SiteSketch, place: Transform3D, size: Vector2, high: float) -> void:
	site.block(place * Vector3(0, high * 0.5 - 1.1, 0), Vector3(size.x + 0.18, high + 2.2, size.y + 0.18), site.shade(TownParts.STONE, 0.1), place.basis, MeshSketch.ALL_FACES - 4)


## Saddle roof with the ridge along local z. With hip > 0 the ends slope too,
## over so many metres, and there is no gable.
static func saddle(site: SiteSketch, place: Transform3D, size: Vector2, eaves: float, rise: float, over: float, hip: float, color: Color) -> void:
	var w: float = size.x * 0.5
	var d: float = size.y * 0.5
	var slope: float = rise / w
	var low: float = eaves - over * slope
	# Straw lies up and down the slope.
	var straw: bool = color == YardParts.THATCH
	for side: float in [-1.0, 1.0]:
		var ridge: float = d + over * 0.8 - hip
		if straw:
			site.base.grain = place.basis * Vector3(-side * w, rise, 0).normalized()
			_straw_courses(site, place, side, w + over, d + over * 0.8, low, eaves + rise, ridge)
		site.roof(place * Vector3(side * (w + over), low, -d - over * 0.8), place * Vector3(side * (w + over), low, d + over * 0.8), place * Vector3(0, eaves + rise, ridge), place * Vector3(0, eaves + rise, -ridge), site.shade(color, 0.06))
		if hip > 0.0:
			var top: Vector3 = place * Vector3(0, eaves + rise, side * ridge)
			var a: Vector3 = place * Vector3(-w - over, low, side * (d + over * 0.8))
			var b: Vector3 = place * Vector3(w + over, low, side * (d + over * 0.8))
			var out: Vector3 = (b - a).cross(top - a).normalized()
			out *= signf(out.y)
			if straw:
				site.base.grain = (top - (a + b) * 0.5).normalized()
				for i: int in 4:
					var t: float = i / 4.0
					var long: float = (w + over) * 2.0 * (1.0 - t)
					site.block(a.lerp(b, 0.5).lerp(top, t) + out * 0.03, Vector3(long, 0.20 if i == 0 else 0.07, 0.16), site.shade(color * 0.7, 0.05), place.basis * Basis(Vector3.RIGHT, side * atan2(rise + over * slope, hip)))
			site.gable(a, b, top, out, color)
			var under: Vector3 = out * -0.12
			site.gable(a + under, b + under, top + under, -out, TownParts.BEAM)
		site.base.grain = Vector3.ZERO
	if straw:
		site.block(place * Vector3(0, eaves + rise + 0.02, 0), Vector3(0.55, 0.26, (d + over * 0.8 - hip) * 2.0 + 0.3), color * 0.8, place.basis)


## Thick lower edges of the bundles of straw, layer over layer.
static func _straw_courses(site: SiteSketch, place: Transform3D, side: float, x: float, z: float, low: float, high: float, ridge: float) -> void:
	for i: int in 4:
		var t: float = i / 4.0
		var at := Vector3(side * x * (1.0 - t), lerpf(low, high, t) + 0.03, 0)
		var long: float = lerpf(z, ridge, t) * 2.0
		site.block(place * at, Vector3(0.16, 0.20 if i == 0 else 0.07, long), site.shade(YardParts.THATCH * 0.7, 0.05), place.basis * Basis(Vector3.BACK, -side * atan2(high - low, x)))


static func _walls(site: SiteSketch, place: Transform3D, size: Vector2, from: float, to: float, color: Color) -> void:
	site.block(place * Vector3(0, (from + to) * 0.5, 0), Vector3(size.x, to - from, size.y), color, place.basis, MeshSketch.ALL_FACES - 4)


static func _gables(site: SiteSketch, place: Transform3D, size: Vector2, eaves: float, rise: float, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		site.gable(place * Vector3(-size.x * 0.5, eaves, side * size.y * 0.5), place * Vector3(size.x * 0.5, eaves, side * size.y * 0.5), place * Vector3(0, eaves + rise, side * size.y * 0.5), place.basis.z * side, color)


static func _opening(site: SiteSketch, place: Transform3D, at: Vector3, size: Vector2, side: int, door: bool) -> void:
	var turn: Basis = place.basis.rotated(Vector3.UP, side * PI * 0.5)
	var p: Vector3 = place * at
	if door:
		var boards: int = maxi(roundi(size.x / 0.26), 3)
		for i: int in boards:
			site.near.box(p + turn * Vector3(((i + 0.5) / boards - 0.5) * size.x, 0, 0.03) - site.origin, Vector3(size.x / boards - 0.015, size.y, 0.06), site.shade(BuildingParts.PLANK * 0.75, 0.2), turn)
		site.block(p, Vector3(size.x, size.y, 0.05), BuildingParts.DARK, turn)
	else:
		site.pane(p + turn.z * 0.03, size, turn, site.rng.randf())
		site.near.box(p + turn * Vector3(size.x * 0.95, 0, 0.05) - site.origin, Vector3(size.x * 0.62, size.y * 1.05, 0.05), site.shade(BuildingParts.PLANK), turn)
	for x: float in [-1.0, 1.0]:
		site.near.box(p + turn * Vector3(x * (size.x * 0.5 + 0.06), 0, 0.05) - site.origin, Vector3(0.13, size.y + 0.2, 0.12), site.shade(TownParts.BEAM), turn)
	for y: float in [-1.0, 1.0]:
		site.near.box(p + turn * Vector3(0, y * (size.y * 0.5 + 0.06), 0.06) - site.origin, Vector3(size.x + 0.3, 0.13, 0.14), site.shade(TownParts.BEAM), turn)


static func _house(site: SiteSketch, place: Transform3D, size: Vector2) -> void:
	var rng: RandomNumberGenerator = site.rng
	var thatched: bool = rng.randf() < 0.45
	var framed: bool = rng.randf() < 0.5
	var foot: float = 0.55
	var eaves: float = foot + rng.randf_range(3.9, 4.6) if size.x > 8.4 else foot + rng.randf_range(2.6, 3.2)
	var rise: float = size.x * (0.52 if thatched else 0.44)
	_foot(site, place, size, foot)
	_walls(site, place, size, foot, eaves, site.shade(LOAM if framed else BuildingParts.LOG * 1.15, 0.1))
	if not thatched:
		_gables(site, place, size, eaves, rise, site.shade(BuildingParts.PLANK * 0.85, 0.1))
	saddle(site, place, size, eaves, rise, 1.15, rise * 0.75 if thatched else 0.0, YardParts.THATCH if thatched else SHINGLES)
	var beam: Color = site.shade(TownParts.BEAM if framed else BuildingParts.LOG * 0.8)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			site.block(place * Vector3(x * size.x * 0.5, (foot + eaves) * 0.5, z * size.y * 0.5), Vector3(0.26, eaves - foot, 0.26), beam, place.basis)
	for side: int in 4:
		var turn: Basis = place.basis.rotated(Vector3.UP, side * PI * 0.5)
		var wide: float = size.x if side % 2 == 0 else size.y
		var out: float = (size.y if side % 2 == 0 else size.x) * 0.5
		var spot := func(x: float, y: float) -> Vector3: return place.origin + turn * Vector3(x, y, out)
		var levels: Array[float] = [foot + 0.1, eaves - 0.12]
		if eaves > 4.0:
			levels.append(foot + 1.95)
		for y: float in levels:
			site.block(spot.call(0.0, y), Vector3(wide, 0.2, 0.14), beam, turn)
		if framed:
			for x: float in [-0.25, 0.25]:
				site.block(spot.call(x * wide, (foot + eaves) * 0.5), Vector3(0.17, eaves - foot, 0.10), beam, turn)
			for x: float in [-1.0, 1.0]:
				# From the corner post down to the sill, joined at both ends.
				var head: Vector3 = spot.call(x * wide * 0.5, minf(foot + 2.0, eaves - 0.2))
				var sill: Vector3 = spot.call(x * wide * 0.30, foot + 0.15)
				site.block((head + sill) * 0.5, Vector3(0.14, head.distance_to(sill), 0.08), beam, turn * Basis(Vector3.BACK, -x * atan2(wide * 0.20, head.y - sill.y)))
	_opening(site, place, Vector3(-size.x * 0.12, foot + 0.95, size.y * 0.5), Vector2(1.05, 1.9), 0, true)
	for x: float in [0.18, 0.38]:
		_opening(site, place, Vector3(x * size.x, foot + 1.25, size.y * 0.5), Vector2(0.62, 0.62), 0, false)
	_opening(site, place, Vector3(size.x * 0.5, foot + 1.25, size.y * 0.15), Vector2(0.6, 0.6), 1, false)
	_opening(site, place, Vector3(-size.x * 0.5, foot + 1.25, 0.0), Vector2(0.6, 0.6), 3, false)
	if eaves > 4.0:
		for x: float in [-0.28, 0.0, 0.28]:
			_opening(site, place, Vector3(x * size.x, foot + 2.95, size.y * 0.5), Vector2(0.62, 0.62), 0, false)
	# Steps, a bench, firewood under the eaves, a dung heap at the back.
	for i: int in 3:
		site.block(place * Vector3(-size.x * 0.12, foot - 0.12 - i * 0.22 - 0.4, size.y * 0.5 + 0.35 + i * 0.3), Vector3(1.5 + i * 0.2, 0.8, 0.5), site.shade(TownParts.STONE), place.basis)
	site.solid(place * Vector3(-size.x * 0.12, foot * 0.5 - 0.42, size.y * 0.5 + 0.75), Vector3(1.6, 0.2, 1.5), place.basis * Basis(Vector3.RIGHT, 0.42))
	var by_wall := site.local(place * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-size.x * 0.5 - 0.35, 0, size.y * 0.24)))
	StreetProps.firewood(site.near, by_wall, rng, size.y * 0.35, 6)
	StreetProps.bench(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(size.x * 0.3, -0.1, size.y * 0.5 + 0.35))), 1.6, rng)
	var heap: Vector3 = site.ground(Vector2((place * Vector3(size.x * 0.5 + 1.9, 0, -size.y * 0.3)).x, (place * Vector3(size.x * 0.5 + 1.9, 0, -size.y * 0.3)).z))
	for i: int in 3:
		site.near.stick(heap + Vector3.UP * (i * 0.26 - 0.1) - site.origin, heap + Vector3.UP * (i * 0.26 + 0.18) - site.origin, 1.15 - i * 0.32, 0.86 - i * 0.32, 9, site.shade(Color(0.095, 0.062, 0.032, 0.35), 0.2))
	site.solid(place * Vector3(0, eaves * 0.5 - 0.6, 0), Vector3(size.x + 0.25, eaves + 1.2, size.y + 0.25), place.basis)


static func _barn(site: SiteSketch, place: Transform3D, size: Vector2) -> void:
	var thatched: bool = site.rng.randf() < 0.55
	var eaves: float = site.rng.randf_range(3.0, 3.6)
	var rise: float = size.x * 0.55
	var boards: Color = site.shade(BuildingParts.OLD_LOG * 0.95, 0.15)
	_foot(site, place, size, 0.4)
	_walls(site, place, size, 0.4, eaves, boards)
	if not thatched:
		_gables(site, place, size, eaves, rise, site.shade(boards, 0.12))
	saddle(site, place, size, eaves, rise, 1.0, rise * 0.65 if thatched else 0.0, YardParts.THATCH if thatched else SHINGLES)
	for z: float in [-0.5, -0.17, 0.17, 0.5]:
		for side: float in [-1.0, 1.0]:
			site.block(place * Vector3(side * size.x * 0.5, eaves * 0.5 + 0.2, z * size.y), Vector3(0.22, eaves - 0.4, 0.24), BuildingParts.LOG * 0.8, place.basis)
	_opening(site, place, Vector3(0, 1.65, size.y * 0.5), Vector2(2.7, 2.6), 0, true)
	_opening(site, place, Vector3(size.x * 0.5, 1.3, size.y * 0.33), Vector2(1.1, 1.8), 1, true)
	# A ramp of earth up to the gate.
	site.block(place * Vector3(0, -0.12, size.y * 0.5 + 1.1), Vector3(3.2, 0.7, 2.6), site.shade(YardParts.SOIL * 1.5), place.basis * Basis(Vector3.RIGHT, 0.2), MeshSketch.ALL_FACES - 4)
	site.solid(place * Vector3(0, -0.12, size.y * 0.5 + 1.1), Vector3(3.2, 0.7, 2.6), place.basis * Basis(Vector3.RIGHT, 0.2))
	StreetProps.ladder(site.near, place * Vector3(-size.x * 0.32, -0.1, size.y * 0.5 + 0.8) - site.origin, place * Vector3(-size.x * 0.32, eaves + 0.4, size.y * 0.5 + 0.12) - site.origin, place.basis.x)
	site.solid(place * Vector3(0, eaves * 0.5 - 0.6, 0), Vector3(size.x + 0.2, eaves + 1.2, size.y + 0.2), place.basis)


## Open or closed shed with a single slope.
static func shed(site: SiteSketch, place: Transform3D, size: Vector2) -> void:
	var back: float = 2.0
	var front: float = 2.85
	var w: float = size.x * 0.5
	var d: float = size.y * 0.5
	var wood: Color = site.shade(BuildingParts.OLD_LOG, 0.2)
	var open: bool = site.rng.randf() < 0.55
	site.block(place * Vector3(0, back * 0.5 - 0.5, -d), Vector3(size.x, back + 1.0, 0.12), wood, place.basis)
	for side: float in [-1.0, 1.0]:
		var low: Vector3 = place * Vector3(side * w, -1.0, -d)
		site.quad(low, low + Vector3.UP * (back + 1.0), place * Vector3(side * w, front, d), place * Vector3(side * w, -1.0, d), place.basis.x * side, wood)
		site.quad(low, low + Vector3.UP * (back + 1.0), place * Vector3(side * w, front, d), place * Vector3(side * w, -1.0, d), -place.basis.x * side, wood * 0.8)
		site.block(place * Vector3(side * w, front * 0.5 - 0.5, d), Vector3(0.2, front + 1.0, 0.2), BuildingParts.LOG, place.basis)
	site.roof(place * Vector3(-w - 0.5, back - 0.12, -d - 0.45), place * Vector3(w + 0.5, back - 0.12, -d - 0.45), place * Vector3(w + 0.5, front + 0.16, d + 0.6), place * Vector3(-w - 0.5, front + 0.16, d + 0.6), site.shade(SHINGLES, 0.1))
	if open:
		StreetProps.firewood(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(-w * 0.35, -0.05, -d + 0.5))), site.rng, size.x * 0.5, 7)
		StreetProps.barrel(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(w * 0.6, -0.05, -d * 0.3))), site.rng)
		site.solid(place * Vector3(0, minf(back, front) * 0.5 - 0.6, 0), Vector3(size.x + 0.1, minf(back, front) + 1.0, size.y), place.basis)
	else:
		site.block(place * Vector3(0, front * 0.5 - 0.5, d), Vector3(size.x, front + 1.0, 0.12), wood, place.basis)
		_opening(site, place, Vector3(0, 0.9, d + 0.05), Vector2(1.2, 1.9), 0, true)
		site.solid(place * Vector3(0, minf(back, front) * 0.5 - 0.6, 0), Vector3(size.x + 0.1, minf(back, front) + 1.0, size.y + 0.1), place.basis)


## Four posts under a roof of straw, full of hay.
static func _hay_store(site: SiteSketch, place: Transform3D, size: Vector2) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			site.pile(place * Vector3(x * size.x * 0.5, -1.0, z * size.y * 0.5), place * Vector3(x * size.x * 0.48, 4.3, z * size.y * 0.48), 0.12, site.shade(BuildingParts.OLD_LOG), 6)
	site.block(place * Vector3(0, 1.2, 0), Vector3(size.x * 0.88, 3.2, size.y * 0.88), site.shade(Color(0.300, 0.245, 0.105, 0.35)), place.basis)
	TownParts.spire(site.base, place * Vector3(0, 3.7, 0) - site.origin, size.x * 0.86, 2.5, 4, YardParts.THATCH, place.basis.get_euler().y + PI * 0.25)
	site.solid(place * Vector3(0, 1.2, 0), Vector3(size.x, 4.4, size.y), place.basis)


static func _chapel(site: SiteSketch, place: Transform3D, size: Vector2) -> void:
	_foot(site, place, size, 0.35)
	_walls(site, place, size, 0.35, 3.0, TownParts.WHITE)
	_gables(site, place, size, 3.0, 2.6, TownParts.WHITE)
	saddle(site, place, size, 3.0, 2.6, 0.4, 0.0, SHINGLES)
	_opening(site, place, Vector3(0, 1.3, size.y * 0.5), Vector2(1.1, 1.9), 0, true)
	for side: int in [1, 3]:
		_opening(site, place, Vector3(size.x * (0.5 if side == 1 else -0.5), 1.9, 0), Vector2(0.4, 0.9), side, false)
	var ridge: Vector3 = place * Vector3(0, 5.4, size.y * 0.2)
	site.block(ridge + Vector3.UP * 0.5, Vector3(0.8, 1.5, 0.8), BuildingParts.PLANK, place.basis)
	TownParts.spire(site.base, ridge + Vector3.UP * 1.2 - site.origin, 0.85, 2.0, 4, SHINGLES, place.basis.get_euler().y + PI * 0.25)
	site.solid(place * Vector3(0, 1.0, 0), Vector3(size.x + 0.2, 4.0, size.y + 0.2), place.basis)


## Brick kiln: a squat battered block with a stoke hole under an open roof.
static func _kiln(site: SiteSketch, place: Transform3D, size: Vector2) -> void:
	var brick := Color(0.300, 0.150, 0.085, 1.0)
	for i: int in 3:
		var less: float = i * 0.5
		site.block(place * Vector3(0, i * 1.3 - 0.4, 0), Vector3(size.x - 1.6 - less, 1.32 + (1.6 if i == 0 else 0.0), size.y - 1.6 - less), site.shade(brick, 0.1), place.basis)
	site.block(place * Vector3(0, 0.6, size.y * 0.5 - 0.78), Vector3(1.2, 1.3, 0.12), BuildingParts.DARK * 0.3, place.basis)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			site.pile(place * Vector3(x * size.x * 0.5, -1.0, z * size.y * 0.5), place * Vector3(x * size.x * 0.5, 4.3, z * size.y * 0.5), 0.15, BuildingParts.OLD_LOG, 6)
	saddle(site, place, size, 4.2, 2.4, 0.9, 0.0, SHINGLES)
	# Tiles put out to dry, and the finished ones.
	for i: int in 6:
		site.near.box(place * Vector3(size.x * 0.5 + 1.6 + (i % 3) * 1.1, 0.22, -2.0 + int(i / 3.0) * 2.4) - site.origin, Vector3(0.8, 0.75, 1.7), site.shade(TownParts.TILE * Color(1, 1, 1, 0) + Color(0, 0, 0, 1), 0.15), place.basis)
	site.solid(place * Vector3(0, 1.4, 0), Vector3(size.x + 0.3, 5.0, size.y + 0.3), place.basis)
