class_name LogHouseTrim
extends RefCounted
## What makes a log house look lived in: beam heads and brackets under the
## roof, a boarded gable, herbs that dry under the eaves, tools on the wall, and
## in front of it a bench, barrels, a ladder. Everything is plain work: carved
## balconies and trim belong to the chalets of much later times.

const HEWN := Color(0.245, 0.140, 0.068, 0.0)
const STRING := Color(0.300, 0.230, 0.130, 0.0)

var _house: LogHouse
var _front: HouseBrush
var _rng: RandomNumberGenerator


func draw(house: LogHouse, base: MeshSketch, near: MeshSketch, green: MeshSketch, rng: RandomNumberGenerator) -> void:
	_house = house
	_rng = rng
	_front = HouseBrush.new()
	_front.base = base
	_front.near = near
	_front.fine = near
	_front.green = green
	_front.rng = rng
	_front.at = Transform3D(Basis.IDENTITY, Vector3(0, 0, house.size.y * 0.5))
	for end: float in [1.0, -1.0]:
		var gable: HouseBrush = _front if end > 0.0 else _front.seen_from(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -house.size.y)))
		_draw_gable(gable, end > 0.0)
	if house.dressed:
		_draw_windows()
	if _house.has_things:
		_put_things()


## Height of the roof's underside over a point of the gable.
func _roof_at(x: float) -> float:
	return _house.base_height + _house.wall_height + _house.roof_rise * (1.0 - absf(x) / (_house.size.x * 0.5))


func _draw_gable(wall: HouseBrush, front: bool) -> void:
	var top: float = _house.base_height + _house.wall_height
	var half: float = _house.size.x * 0.5
	var out: float = _house.gable_overhang
	# Purlins stand out and carry the roof; carved arms help them. Wider than the logs
	# they lie on, or both faces flicker.
	for x: float in [-half, -half * 0.5, 0.0, half * 0.5, half]:
		var y: float = _roof_at(x) - 0.17
		wall.block(Vector3(x, y, out * 0.5 - 0.1), Vector3(0.30, 0.23, out + 0.1), wall.shade(BuildingParts.LOG))
		if front or absf(x) > half * 0.9:
			wall.bracket(Vector3(x, y - 0.1, 0.12), out * 0.72, 0.62, 0.15, BuildingParts.LOG)
	# Boards along the slanting edges; where they cross at the top, one lies before the other.
	for side: float in [-1.0, 1.0]:
		var outer: float = half + _house.eaves * 0.96
		var a := Vector2(side * outer, _roof_at(outer) + 0.02)
		var b := Vector2(0, _roof_at(0.0) + 0.04)
		wall.block(Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, out + 0.03 + side * 0.01), Vector3(a.distance_to(b), 0.24, 0.05), wall.shade(BuildingParts.PLANK), Basis(Vector3.BACK, (b - a).angle()))
	if not _house.dressed:
		return
	# Upright boards close the gable, with a hatch.
	var boards: int = int(half * 2.0 / 0.26)
	wall.gloom(0.25, 0.7, top, top + _house.roof_rise)
	for i: int in boards:
		var x: float = ((i + 0.5) / boards - 0.5) * half * 2.0
		var high: float = _roof_at(absf(x) + 0.13) - top - 0.02
		if high > 0.12:
			wall.slab(Vector3(x, top + high * 0.5, 0.16), Vector3(0.245, high, 0.05), wall.shade(BuildingParts.PLANK * 0.9, 0.2))
	wall.slab(Vector3(0, top + 0.10, 0.19), Vector3(half * 2.0 + 0.3, 0.13, 0.08), HEWN)
	if _house.roof_rise > 1.3:
		var middle := Vector3(0, top + _house.roof_rise * 0.42, 0.19)
		wall.slab(middle, Vector3(0.46, 0.46, 0.06), BuildingParts.DARK)
		for side: float in [-1.0, 1.0]:
			wall.slab(middle + Vector3(side * 0.27, 0, 0.03), Vector3(0.09, 0.62, 0.08), HEWN)
			wall.slab(middle + Vector3(0, side * 0.27, 0.05), Vector3(0.62, 0.09, 0.08), HEWN)


## Heavy lintels and sills; between them things hang on wooden pegs.
func _draw_windows() -> void:
	for opening: Dictionary in _house.openings:
		var wall: HouseBrush = _wall(opening.side)
		# Along the back and the right side the wall's own x runs the other way.
		var x: float = opening.at if opening.side == LogHouse.Wall.FRONT or opening.side == LogHouse.Wall.LEFT else -opening.at
		var foot: float = _house.base_height + opening.bottom
		var w: float = opening.width
		wall.slab(Vector3(x, foot + opening.height + 0.13, 0.20), Vector3(w + 0.5, 0.19, 0.17), wall.shade(HEWN))
		if opening.kind == "window" or opening.kind == "lit":
			wall.slab(Vector3(x, foot - 0.10, 0.22), Vector3(w + 0.34, 0.11, 0.22), wall.shade(HEWN))
	var high: float = _house.base_height + minf(_house.gallery_height if _house.gallery_height > 0.0 else _house.wall_height, 2.6) - 0.35
	for side: LogHouse.Wall in [LogHouse.Wall.FRONT, LogHouse.Wall.RIGHT]:
		var wall: HouseBrush = _wall(side)
		var half: float = (_house.size.x if side == LogHouse.Wall.FRONT else _house.size.y) * 0.5
		var x: float = -half + 0.5
		while x < half - 0.4:
			if _is_free(side, x, 0.45):
				_hang(wall, Vector3(x, high, 0.20))
			x += _rng.randf_range(0.55, 1.3)


func _wall(side: LogHouse.Wall) -> HouseBrush:
	var turn := Basis(Vector3.UP, [0.0, PI, -PI * 0.5, PI * 0.5][side])
	var half: float = (_house.size.y if side <= LogHouse.Wall.BACK else _house.size.x) * 0.5
	return _front.seen_from(Transform3D(turn, Vector3(0, 0, -_house.size.y * 0.5) + turn.z * half))


## No door or window at this spot. x as seen from outside.
func _is_free(side: LogHouse.Wall, x: float, room: float) -> bool:
	return _house.openings.all(func(o: Dictionary) -> bool:
		var at: float = o.at if side == LogHouse.Wall.FRONT or side == LogHouse.Wall.LEFT else -o.at
		return o.side != side or absf(at - x) > float(o.width) + room)


## Herbs, onions, a rake, a scythe or a yoke on a peg.
func _hang(wall: HouseBrush, peg: Vector3) -> void:
	wall.stick(peg - Vector3(0, 0, 0.12), peg + Vector3(0, 0.03, 0.10), 0.022, HEWN, 5)
	match _rng.randi() % 5:
		0:
			for i: int in 7:
				var p: Vector3 = peg + Vector3(_rng.randf_range(-0.07, 0.07), -0.16 - _rng.randf() * 0.18, 0.05)
				wall.leaves(p, Vector3(_rng.randf_range(-1, 1), -0.3, 1.0), 0.26, Color(0.120, 0.165, 0.045))
			wall.stick(peg, peg - Vector3(0, 0.14, 0), 0.03, STRING, 5)
		1:
			for i: int in 8:
				var p: Vector3 = peg + Vector3(0.05 * (1 if i % 2 == 0 else -1), -0.08 - i * 0.055, 0.04)
				wall.near.stick(wall.at * p, wall.at * (p - Vector3(0, 0.075, 0)), 0.045, 0.020, 6, Color(0.500, 0.210, 0.055, 0.0))
		2:
			wall.stick(peg + Vector3(0, 0.05, 0.04), peg + Vector3(0.06, -1.65, 0.04), 0.02, BuildingParts.PLANK, 5)
			wall.stick(peg + Vector3(-0.26, 0.0, 0.05), peg + Vector3(0.26, 0.0, 0.05), 0.025, BuildingParts.PLANK, 5)
			for i: int in 7:
				wall.stick(peg + Vector3((i - 3) * 0.08, 0.0, 0.05), peg + Vector3((i - 3) * 0.08, 0.11, 0.07), 0.009, BuildingParts.PLANK, 3)
		3:
			wall.stick(peg + Vector3(-0.1, 0.0, 0.04), peg + Vector3(0.12, -1.6, 0.04), 0.022, BuildingParts.PLANK, 5)
			for i: int in 4:
				var a := Vector2(-0.1 + i * 0.17, 0.02 - i * i * 0.022)
				var b := Vector2(-0.1 + (i + 1) * 0.17, 0.02 - (i + 1) * (i + 1) * 0.022)
				wall.trim(peg + Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0.05), Vector3(a.distance_to(b) + 0.02, 0.085 - i * 0.017, 0.012), ShopGoods.IRON * 2.4, Basis(Vector3.BACK, (b - a).angle()))
		_:
			for i: int in 8:
				var a: float = TAU * i / 8.0
				var b: float = TAU * (i + 1) / 8.0
				wall.stick(peg + Vector3(sin(a) * 0.17, cos(a) * 0.17 - 0.17, 0.05), peg + Vector3(sin(b) * 0.17, cos(b) * 0.17 - 0.17, 0.05), 0.018, STRING, 4)


## Ground height at a spot beside the house, in the house's own coordinates.
func _spot(x: float, z: float, turn: float = 0.0) -> Transform3D:
	var stands: Transform3D = Ahead.placed(_house)
	var world: Vector3 = stands * Vector3(x, 0, z)
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, TerrainShape.shared().height_at(world.x, world.z) - stands.origin.y, z))


## Along the front, but never where a door opens.
func _put_things() -> void:
	var half := _house.size * 0.5
	var near: MeshSketch = _front.near
	_front.gloom(0.0, 0.0, 0.0, 1.0)
	var free: Array[float] = []
	for x: float in [-half.x + 0.9, 0.0, half.x - 0.9]:
		if _house.openings.all(func(o: Dictionary) -> bool: return o.side != LogHouse.Wall.FRONT or o.kind == "window" or o.kind == "lit" or absf(o.at - x) > o.width * 0.5 + 0.85):
			free.append(x)
	var front: float = half.y + 0.55
	if _house.dressed:
		for i: int in free.size():
			var place: Transform3D = _spot(free[i], front)
			match (i + _house.build_seed) % 3:
				0:
					StreetProps.bench(near, place, 1.6, _rng)
				1:
					StreetProps.barrel(near, place, _rng)
					StreetProps.basket(near, _spot(free[i] + 0.65, front + 0.1), _rng)
				_:
					StreetProps.firewood(near, _spot(free[i], front - 0.1), _rng, 1.4, 4)
		_chopping_block(_spot(-half.x - 2.3, -half.y * 0.2))
	else:
		if not free.is_empty():
			StreetProps.hay(near, _spot(free[0], half.y + 1.1), _rng, 0.8)
		StreetProps.wheel(near, _spot(free[-1] if free.size() > 1 else half.x - 0.6, half.y + 0.32) * Vector3(0, 0.46, 0), Vector3(0, 0.25, 1).normalized(), 0.46)
	var foot: Transform3D = _spot(half.x + 1.0, half.y * 0.35)
	StreetProps.ladder(near, foot.origin, Vector3(half.x + 0.25, _house.base_height + minf(_house.wall_height, 2.3), half.y * 0.25), Vector3.BACK)


## Stump with an axe in it, split wood around.
func _chopping_block(place: Transform3D) -> void:
	var near: MeshSketch = _front.near
	near.cut_log(place.origin - Vector3.UP * 0.1, place.origin + Vector3.UP * 0.48, 0.30, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	near.stick(place * Vector3(0.05, 0.50, 0), place * Vector3(0.55, 0.92, 0.1), 0.022, 0.026, 5, BuildingParts.PLANK)
	near.box(place * Vector3(0.03, 0.52, 0), Vector3(0.05, 0.22, 0.13), ShopGoods.IRON * 1.8, Basis(Vector3.BACK, 0.7))
	for i: int in 9:
		var turn := Basis(Vector3.UP, _rng.randf() * TAU)
		var p: Vector3 = place * (turn * Vector3(_rng.randf_range(0.45, 0.95), 0.07, 0))
		near.cut_log(p - turn.z * 0.18, p + turn.z * 0.18, 0.065, BuildingParts.shade(BuildingParts.OLD_LOG, _rng), BuildingParts.CUT_WOOD, 5)
