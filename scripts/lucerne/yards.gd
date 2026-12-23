class_name Yards
extends RefCounted
## Fills gardens and yards according to their use. An area has four corners,
## its first side lies below or at the gate.

const Use := GroundsPlan.Use
const STONE_FENCE: int = 2


## How a point lies between the corners: u along the first side, v away from it.
static func inside(corners: PackedVector2Array, u: float, v: float) -> Vector2:
	return corners[0].lerp(corners[1], u).lerp(corners[3].lerp(corners[2], u), v)


## One garden of the slope: dry walls between its terraces, then the plants.
static func draw_terraces(site: SiteSketch, corners: PackedVector2Array, terraces: int, use: GroundsPlan.Use) -> void:
	var long: float = corners[0].distance_to(corners[3]) + 3.6
	for i: int in range(1, terraces):
		var v: float = (float(i) / terraces * long - 1.8 - 0.35) / (long - 3.6)
		var feet := PackedVector3Array()
		var high: float = 0.0
		# A gap with steps, never at the same place.
		var gap: float = site.rng.randf_range(0.2, 0.8)
		for part: int in 11:
			var u: float = part / 10.0
			var at: Vector2 = inside(corners, u, v)
			var up: Vector2 = (corners[3] - corners[0]).normalized()
			var low: Vector3 = site.ground(at - up * 0.75)
			high = maxf(high, site.ground(at + up * 1.0).y - low.y)
			if absf(u - gap) < 0.055:
				if feet.size() > 1:
					YardParts.wall(site, feet, clampf(high + 0.12, 0.5, 2.4), 0.8)
				feet = PackedVector3Array()
				high = 0.0
				_steps(site, at, up)
				continue
			feet.append(Vector3(at.x, low.y, at.y))
		if feet.size() > 1:
			YardParts.wall(site, feet, clampf(high + 0.12, 0.5, 2.4), 0.8)
	for i: int in terraces:
		var from: float = maxf((float(i) / terraces * long - 1.8 + 0.9) / (long - 3.6), 0.03)
		var to: float = minf((float(i + 1) / terraces * long - 1.8 - 1.1) / (long - 3.6), 0.97)
		var piece: PackedVector2Array = [inside(corners, 0.04, from), inside(corners, 0.96, from), inside(corners, 0.96, to), inside(corners, 0.04, to)]
		_plant(site, piece, use, i)


static func _steps(site: SiteSketch, at: Vector2, up: Vector2) -> void:
	var low: float = site.ground(at - up * 1.1).y
	var high: float = site.ground(at + up * 1.3).y
	var count: int = maxi(ceili((high - low) / 0.24), 1)
	var turn := Basis(Vector3.UP, atan2(up.x, up.y))
	for i: int in count:
		var p: Vector2 = at + up * lerpf(-1.1, 1.1, (i + 0.5) / count)
		site.block(Vector3(p.x, lerpf(low, high, (i + 1.0) / count) - 0.3, p.y), Vector3(1.35 + site.rng.randf_range(-0.12, 0.12), 0.6, 2.4 / count + 0.12), site.shade(YardParts.DRY_STONE, 0.2), turn)
	var slope: float = atan2(high - low, 2.4)
	site.solid(Vector3(at.x, (low + high) * 0.5 - 0.12, at.y), Vector3(1.4, 0.25, 2.5 / cos(slope)), turn * Basis(Vector3.RIGHT, -slope))


static func draw_yard(site: SiteSketch, corners: PackedVector2Array, use: GroundsPlan.Use) -> void:
	var fence: int = {Use.BEDS: 0, Use.HERBS: 0, Use.POULTRY: 0, Use.WOOD: 1, Use.GRAVES: STONE_FENCE, Use.POND: -1, Use.VINES: STONE_FENCE}.get(use, 1)
	if fence >= 0:
		YardParts.enclose(site, corners, fence)
	var piece := PackedVector2Array()
	for k: int in 4:
		piece.append(corners[k].move_toward((corners[0] + corners[1] + corners[2] + corners[3]) * 0.25, 1.5))
	_plant(site, piece, use, site.rng.randi() % 4)


## number: which terrace; decides what may stand on only one of them.
static func _plant(site: SiteSketch, area: PackedVector2Array, use: GroundsPlan.Use, number: int) -> void:
	var rng: RandomNumberGenerator = site.rng
	var wide: float = area[0].distance_to(area[1])
	var deep: float = area[1].distance_to(area[2])
	match use:
		Use.BEDS:
			_beds(site, area, wide, deep)
			if number == 1:
				_hut(site, inside(area, 0.88, 0.5))
		Use.VINES:
			var rows: int = maxi(roundi(deep / 1.75), 1)
			for i: int in rows:
				var v: float = (i + 0.5) / rows
				YardParts.vine_row(site, inside(area, rng.randf_range(0.0, 0.04), v), inside(area, rng.randf_range(0.96, 1.0), v))
		Use.HERBS:
			_beds(site, area, wide, deep * 0.6)
			if number == 0:
				for i: int in 4:
					_hive(site, inside(area, 0.15 + i * 0.09, 0.86))
		Use.HAY:
			if number % 2 == 1 or deep > 12.0:
				YardParts.hay_pole(site, inside(area, rng.randf_range(0.2, 0.8), 0.5), rng.randf_range(1.0, 1.35))
		Use.GOATS:
			if number == 0:
				_hut(site, inside(area, 0.5, 0.75), 1.5)
			_trough(site, inside(area, 0.25, 0.4), rng.randf() * TAU)
		Use.POULTRY:
			if number <= 1:
				_hut(site, inside(area, 0.3 + 0.4 * number, 0.65))
			_trough(site, inside(area, 0.6, 0.3), 0.3)
		Use.WOOD:
			for i: int in 3:
				YardParts.timber_stack(site, inside(area, 0.22, 0.2 + i * 0.3), 1.45 + rng.randf_range(-0.12, 0.12), rng.randf_range(3.6, 5.0))
			_saw_horse(site, inside(area, 0.72, 0.35))
			FarmBuildings.shed(site, Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.06), site.ground(inside(area, 0.80, 0.80), 0.1)), Vector2(5.6, 3.6))
		Use.GRAVES:
			var rows: int = int(deep / 3.1)
			var columns: int = int(wide / 1.55)
			for row: int in rows:
				for i: int in columns:
					if rng.randf() < 0.74 and i != int(columns * 0.5):
						YardParts.grave_cross(site, inside(area, (i + 0.5 + rng.randf_range(-0.2, 0.2)) / columns, (row + 0.3 + rng.randf_range(-0.09, 0.09)) / rows), rng.randf_range(-0.12, 0.12))
		Use.BLEACH:
			# Lengths of linen spread on the grass, to be whitened by sun and dew.
			for i: int in maxi(int(wide / 2.6), 1):
				if rng.randf() < 0.3:
					continue
				var u: float = (i + 0.5) / maxi(int(wide / 2.6), 1)
				_linen(site, inside(area, u, 0.12), inside(area, u, 0.88))
		Use.POND:
			_pond(site, area)


static func _beds(site: SiteSketch, area: PackedVector2Array, wide: float, deep: float) -> void:
	var count: int = maxi(int(wide / 2.15), 1)
	var parts: int = maxi(roundi(deep / 7.0), 1)
	for part: int in parts:
		for i: int in count:
			var u: float = (i + 0.5) / count
			site.rng.randf()
			var from: Vector2 = inside(area, u, (part + 0.06) / parts * minf(deep / area[1].distance_to(area[2]), 1.0))
			var to: Vector2 = inside(area, u, (part + 0.90) / parts * minf(deep / area[1].distance_to(area[2]), 1.0))
			YardParts.bed(site, from, to, 1.15, site.rng.randi() % 4)


static func _hut(site: SiteSketch, at: Vector2, scale: float = 1.0) -> void:
	var facing: float = site.rng.randf_range(-0.3, 0.3)
	var size := Vector2(2.6, 2.1) * scale
	FarmBuildings.shed(site, Transform3D(Basis(Vector3.UP, facing), site.ground(at, 0.12)), size)


static func _hive(site: SiteSketch, at: Vector2) -> void:
	var foot: Vector3 = site.ground(at) - site.origin
	site.near.box(foot + Vector3(0, 0.42, 0), Vector3(0.62, 0.06, 0.55), BuildingParts.PLANK)
	for x: float in [-0.22, 0.22]:
		site.near.stick(foot + Vector3(x, -0.2, 0), foot + Vector3(x, 0.40, 0), 0.04, 0.04, 4, BuildingParts.OLD_LOG)
	var last := Vector2(0.23, 0.45)
	for ring: Vector2 in [Vector2(0.24, 0.62), Vector2(0.21, 0.76), Vector2(0.14, 0.86), Vector2(0.03, 0.92)]:
		site.near.stick(foot + Vector3.UP * last.y, foot + Vector3.UP * ring.y, last.x + 0.015, ring.x, 9, site.shade(KitchenGarden.STRAW, 0.08))
		last = ring


static func _trough(site: SiteSketch, at: Vector2, facing: float) -> void:
	var foot: Vector3 = site.ground(at)
	var turn := Basis(Vector3.UP, facing)
	site.near.box(foot + Vector3.UP * 0.22 - site.origin, Vector3(1.7, 0.5, 0.5), site.shade(BuildingParts.OLD_LOG), turn)
	site.near.box(foot + Vector3.UP * 0.475 - site.origin, Vector3(1.5, 0.02, 0.34), Color(0.05, 0.05, 0.02, 0.7), turn)
	site.solid(foot + Vector3.UP * 0.2, Vector3(1.7, 0.6, 0.5), turn)


static func _saw_horse(site: SiteSketch, at: Vector2) -> void:
	var foot: Vector3 = site.ground(at)
	for x: float in [-0.7, 0.7]:
		for z: float in [-1.0, 1.0]:
			site.post(foot + Vector3(x, -0.1, z * 0.45), foot + Vector3(x, 1.15, -z * 0.18), 0.05, BuildingParts.OLD_LOG)
	site.near.cut_log(foot + Vector3(-1.5, 1.05, 0) - site.origin, foot + Vector3(1.4, 1.02, 0.05) - site.origin, 0.16, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 8)
	for i: int in 9:
		var p: Vector3 = foot + Vector3(site.rng.randf_range(-1.6, 1.6), 0.09, site.rng.randf_range(0.8, 1.9))
		var out: Vector3 = Vector3(site.rng.randf_range(-1, 1), 0, site.rng.randf_range(-1, 1)).normalized() * 0.2
		site.near.cut_log(p - out - site.origin, p + out - site.origin, 0.09, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 5)
	site.solid(foot + Vector3.UP * 0.5, Vector3(2.6, 1.3, 0.8))


static func _linen(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var side: Vector2 = (to - from).normalized().orthogonal() * 0.42
	var feet: PackedVector3Array = YardParts.on_ground(site, from, to, 1.2)
	for i: int in feet.size() - 1:
		var across := Vector3(side.x, 0, side.y)
		var up: Vector3 = Vector3.UP * (0.10 + 0.03 * (i % 2))
		var next: Vector3 = Vector3.UP * (0.10 + 0.03 * ((i + 1) % 2))
		site.quad(feet[i] - across + up, feet[i + 1] - across + next, feet[i + 1] + across + next, feet[i] + across + up, Vector3.UP, Color(0.74, 0.70, 0.60, 0.35))


## Watering place for horses, with a rim of stones.
static func _pond(site: SiteSketch, area: PackedVector2Array) -> void:
	var middle: Vector2 = (area[0] + area[1] + area[2] + area[3]) * 0.25
	const SIDES: int = 18
	var level: float = INF
	var rim := PackedVector2Array()
	for i: int in SIDES:
		var angle: float = TAU * i / SIDES
		rim.append(middle + Vector2(cos(angle) * 5.2, sin(angle) * 3.3) * (1.0 + 0.10 * sin(i * 2.1)))
		level = minf(level, site.shape.height_at(rim[i].x, rim[i].y))
	level = maxf(level, site.shape.height_at(middle.x, middle.y)) + 0.10
	for i: int in SIDES:
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % SIDES]
		var water := Color(0.045, 0.060, 0.045, 0.7)
		site.base.triangle(Vector3(middle.x, level, middle.y) - site.origin, Vector3(b.x, level, b.y) - site.origin, Vector3(a.x, level, a.y) - site.origin, [Vector3.UP, Vector3.UP, Vector3.UP], [water, water, water])
		var along: Vector2 = b - a
		site.block(Vector3((a.x + b.x) * 0.5, level - 0.55, (a.y + b.y) * 0.5), Vector3(along.length() * 1.04, 1.35 + site.rng.randf_range(-0.1, 0.1), site.rng.randf_range(0.45, 0.65)), site.shade(YardParts.DRY_STONE, 0.2), Basis(Vector3.UP, -along.angle()))
	site.solid(Vector3(middle.x, level - 0.4, middle.y), Vector3(8.2, 1.0, 5.0))
