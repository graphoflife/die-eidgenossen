class_name Church
extends RefCounted
## Late medieval church: nave with side aisles behind buttresses, a choir with
## tall windows, a deep portal and, for the great church, two west towers.
## Local +z = front (west), the foot of the walls lies at y = 0.

const DEEP: float = 0.42              ## the windows lie this deep in the wall
const WALL := Color(0.660, 0.610, 0.495, 1.0)
const STONE := Color(0.355, 0.335, 0.290, 1.0)
const AISLE: float = 4.2
const AISLE_WALL: float = 5.2
const FOOT: float = 2.4               ## the walls go down this far into the ground

var nave: Vector3
var towers: bool

var _site: SiteSketch
var _brush: HouseBrush
var _place: Transform3D
var _half: float


static func draw(site: SiteSketch, place: Transform3D, size: Vector3, with_towers: bool) -> void:
	var church := Church.new()
	church.nave = size
	church.towers = with_towers
	church._site = site
	church._place = place
	church._half = size.x * 0.5
	church._brush = HouseBrush.new()
	church._brush.base = site.base
	church._brush.near = site.near
	church._brush.fine = site.near
	church._brush.green = site.green
	church._brush.rng = site.rng
	church._brush.at = site.local(place)
	church._draw()


func _draw() -> void:
	var front: float = nave.z * 0.5
	var back: float = -nave.z * 0.5
	var aisle_front: float = front - (6.0 if towers else 0.0)
	for side: float in [-1.0, 1.0]:
		_long_wall(side, _half + AISLE, back + 1.0, aisle_front, -FOOT, AISLE_WALL, Vector2(1.05, 2.9), 1.45, 0.0)
		_long_wall(side, _half, back, front, AISLE_WALL + 1.2, nave.y, Vector2(0.95, 2.3), nave.y - 3.0, 0.0)
		_buttresses(side, back + 1.0, aisle_front)
		_lean_to(side, back + 1.0, aisle_front)
	_main_roof(front, back)
	_choir(back)
	_west_front(front)
	if towers:
		for side: float in [-1.0, 1.0]:
			_tower(Vector3(side * (_half + 1.3), 0, front - 3.0), 6.6)
	else:
		_ridge_turret(front * 0.3)
	# The aisles begin a metre behind the nave, and end before the towers.
	_site.solid(_place * Vector3(0, nave.y * 0.5 - 1.5, 0), Vector3(nave.x, nave.y + 3.0, nave.z), _place.basis)
	var aisles: float = AISLE_WALL - 0.25 + FOOT
	_site.solid(_place * Vector3(0, aisles * 0.5 - FOOT, (back + 1.0 + aisle_front) * 0.5), Vector3(nave.x + AISLE * 2.0, aisles, aisle_front - back - 1.0), _place.basis)


func _face(side: float) -> Basis:
	return Basis(Vector3.UP, side * PI * 0.5)


## Side wall with a row of pointed windows between two z.
func _long_wall(side: float, x: float, from: float, to: float, low: float, high: float, window: Vector2, sill: float, shift: float) -> void:
	var long: float = to - from
	var middle: float = (from + to) * 0.5
	var wall: HouseBrush = _brush.seen_from(Transform3D(_face(side), Vector3(side * x, 0, middle)))
	var bays: int = _bays(long)
	var holes: Array[WallHole] = []
	for i: int in bays:
		holes.append(WallHole.make(((i + 0.5) / bays - 0.5) * long + shift, sill, window.x, window.y, window.x * 0.85))
	wall.wall(-long * 0.5, long * 0.5, low, high, 0.0, holes, DEEP, WALL, STONE)
	for hole: WallHole in holes:
		_window(wall, hole)
	# A plinth below and a moulding under the eaves.
	if low < 0.0:
		wall.slab(Vector3(0, -0.75, 0.06), Vector3(long + 0.2, 2.9, 0.26), STONE)
		wall.slab(Vector3(0, 0.74, 0.05), Vector3(long + 0.2, 0.13, 0.34), STONE * 1.15)
	wall.slab(Vector3(0, high - 0.16, 0.08), Vector3(long, 0.24, 0.30), STONE * 1.1)


static func _bays(long: float) -> int:
	return maxi(roundi(long / 5.4), 2)


func _window(wall: HouseBrush, hole: WallHole) -> void:
	wall.stone_frame(hole, 0.0, STONE * 1.15, 0.20)
	wall.pane(Vector3(hole.x, hole.y + hole.h * 0.5, -DEEP + 0.03), Vector2(hole.w, hole.h))
	# One stone post that forks at the top.
	wall.trim(Vector3(hole.x, hole.y + (hole.h - hole.rise) * 0.5, -DEEP + 0.12), Vector3(0.11, hole.h - hole.rise, 0.14), STONE * 1.2)
	for side: float in [-1.0, 1.0]:
		wall.trim(Vector3(hole.x + side * hole.w * 0.17, hole.spring() + hole.rise * 0.32, -DEEP + 0.12), Vector3(0.09, hole.rise * 0.9, 0.13), STONE * 1.2, Basis(Vector3.BACK, side * -0.55))
	wall.slab(Vector3(hole.x, hole.y - 0.08, 0.07), Vector3(hole.w + 0.34, 0.16, 0.26), STONE * 1.15)


func _buttresses(side: float, from: float, to: float) -> void:
	var long: float = to - from
	var bays: int = _bays(long)
	for i: int in bays + 1:
		if i == bays and towers:
			continue
		var z: float = from + long * i / bays
		_buttress(Transform3D(_face(side), Vector3(side * (_half + AISLE), 0, z)), AISLE_WALL - 0.5)


func _buttress(place: Transform3D, high: float) -> void:
	var b: HouseBrush = _brush.seen_from(place)
	var tone: Color = _site.shade(STONE, 0.06)
	b.slab(Vector3(0, high * 0.27 - 0.9, 0.5), Vector3(0.82, high * 0.55 + 1.8, 1.0), tone)
	b.slab(Vector3(0, high * 0.68, 0.30), Vector3(0.72, high * 0.36, 0.60), tone)
	# Sloping stones throw off the rain.
	b.slab(Vector3(0, high * 0.57, 0.66), Vector3(0.90, 0.13, 0.66), tone * 1.2, Basis(Vector3.RIGHT, 0.72))
	b.slab(Vector3(0, high * 0.90, 0.30), Vector3(0.80, 0.13, 0.80), tone * 1.2, Basis(Vector3.RIGHT, 0.72))
	_site.solid(_place * (place * Vector3(0, 1.0, 0.5)), Vector3(0.8, 5.0, 1.0), _place.basis * place.basis)


func _lean_to(side: float, from: float, to: float) -> void:
	var outer: float = _half + AISLE + 0.55
	var rise: float = 1.75
	_site.roof(_place * Vector3(side * outer, AISLE_WALL - 0.25, from - 0.3), _place * Vector3(side * outer, AISLE_WALL - 0.25, to), _place * Vector3(side * _half, AISLE_WALL + rise, to), _place * Vector3(side * _half, AISLE_WALL + rise, from - 0.3), TownParts.OLD_TILE)
	# Closed ends under the lean-to roof.
	for z: float in [from, to]:
		var out: Vector3 = _place.basis * Vector3(0, 0, signf(z))
		_site.quad(_place * Vector3(side * (_half + AISLE), -FOOT, z), _place * Vector3(side * (_half + AISLE), AISLE_WALL, z), _place * Vector3(side * _half, AISLE_WALL + rise - 0.1, z), _place * Vector3(side * _half, -FOOT, z), out, WALL)


func _main_roof(front: float, back: float) -> void:
	var rise: float = _half * 1.45
	for side: float in [-1.0, 1.0]:
		_site.roof(_place * Vector3(side * (_half + 0.65), nave.y - 0.55, back - 0.2), _place * Vector3(side * (_half + 0.65), nave.y - 0.55, front + 0.1), _place * Vector3(0, nave.y + rise, front + 0.1), _place * Vector3(0, nave.y + rise, back - 0.2), TownParts.TILE)
	# A step gable of cut stone at the front.
	_site.gable(_place * Vector3(-_half, nave.y, front), _place * Vector3(_half, nave.y, front), _place * Vector3(0, nave.y + rise, front), _place.basis.z, WALL)
	_site.gable(_place * Vector3(-_half, nave.y, back), _place * Vector3(_half, nave.y, back), _place * Vector3(0, nave.y + rise, back), -_place.basis.z, WALL)
	for side: float in [-1.0, 1.0]:
		for i: int in 9:
			var t: float = (i + 0.5) / 9.0
			_site.block(_place * Vector3(side * _half * (1.0 - t), nave.y + rise * t + 0.15, front + 0.05), Vector3(_half / 9.0 + 0.12, 0.42, 0.62), _site.shade(STONE * 1.1, 0.1), _place.basis * Basis(Vector3.BACK, side * -atan2(rise, _half)))
	_site.block(_place * Vector3(0, nave.y + rise + 0.7, front + 0.05), Vector3(0.18, 1.3, 0.18), STONE * 1.2, _place.basis)
	_site.block(_place * Vector3(0, nave.y + rise + 0.9, front + 0.05), Vector3(0.72, 0.17, 0.17), STONE * 1.2, _place.basis)


## Five sides of an eight-sided room, higher windows than anywhere else.
func _choir(back: float) -> void:
	var radius: float = _half * 0.98
	var high: float = nave.y - 0.6
	var center := Vector3(0, 0, back)
	var width: float = 2.0 * radius * tan(PI / 8.0)
	for i: int in 5:
		var turn := Basis(Vector3.UP, PI + (i - 2) * PI / 4.0)
		var wall: HouseBrush = _brush.seen_from(Transform3D(turn, center + turn.z * radius))
		var holes: Array[WallHole] = [WallHole.make(0.0, 2.3, 1.15, high - 4.2, 1.0)]
		wall.wall(-width * 0.5, width * 0.5, -FOOT, high, 0.0, holes, DEEP, WALL, STONE)
		_window(wall, holes[0])
		_site.solid(_place * (center + turn.z * radius * 0.5 + Vector3.UP * (high * 0.5 - 1.0)), Vector3(width, high + 2.0, radius), _place.basis * turn)
		wall.slab(Vector3(0, -0.75, 0.06), Vector3(width + 0.12, 2.9, 0.26), STONE)
		wall.slab(Vector3(0, high - 0.16, 0.10), Vector3(width + 0.15, 0.24, 0.34), STONE * 1.1)
		if i < 4:
			var corner := Basis(Vector3.UP, PI + (i - 1.5) * PI / 4.0)
			_buttress(Transform3D(corner, center + corner.z * radius / cos(PI / 8.0) * 0.97), high - 1.2)
	TownParts.spire(_site.base, _place * (center + Vector3(0, high - 0.1, 0)) - _site.origin, radius / cos(PI / 8.0) + 0.6, _half * 1.45 + 0.4, 8, TownParts.TILE, _place.basis.get_euler().y + PI / 8.0)


func _west_front(front: float) -> void:
	var wall: HouseBrush = _brush.seen_from(Transform3D(Basis.IDENTITY, Vector3(0, 0, front)))
	var door := WallHole.make(0.0, 0.0, 2.3, 3.7, 1.5)
	var window := WallHole.make(0.0, 6.2, 2.4, nave.y - 7.0, 1.7)
	var doors: Array[WallHole] = [door]
	var windows: Array[WallHole] = [window]
	wall.wall(-_half, _half, -FOOT, 5.6, 0.0, doors, 0.9, WALL, STONE)
	wall.wall(-_half, _half, 5.6, nave.y + 0.01, 0.0, windows, DEEP, WALL, STONE)
	# Four frames, each wider than the one behind it.
	for i: int in 4:
		var frame := WallHole.make(0.0, 0.0, 2.3 + i * 0.42, 3.7 + i * 0.21, 1.5 + i * 0.21)
		wall.at = wall.at.translated_local(Vector3(0, 0, -0.62 if i == 0 else 0.22))
		wall.stone_frame(frame, 0.0, STONE * (0.95 + i * 0.09), 0.24)
	wall.at = wall.at.translated_local(Vector3(0, 0, -0.04))
	for i: int in 8:
		wall.trim(Vector3((i - 3.5) * 0.29, 1.85, -0.78), Vector3(0.28, 3.7, 0.08), _site.shade(BuildingParts.PLANK * 0.62, 0.15))
	for y: float in [0.9, 2.5]:
		wall.trim(Vector3(0, y, -0.72), Vector3(2.2, 0.09, 0.05), BuildingParts.DARK)
	wall.stone_frame(window, 0.0, STONE * 1.15, 0.26)
	wall.pane(Vector3(0, window.y + window.h * 0.5, -DEEP + 0.03), Vector2(window.w, window.h))
	for x: float in [-0.42, 0.42]:
		wall.trim(Vector3(x, window.y + (window.h - 0.6) * 0.5, -DEEP + 0.12), Vector3(0.13, window.h - 0.6, 0.15), STONE * 1.2)
	for i: int in 6:
		# Six small arcs of tracery make a round eye in the head of the window.
		wall.trim(Vector3(0, window.spring() + 0.55, -DEEP + 0.12) + Basis(Vector3.BACK, TAU * i / 6.0) * Vector3(0, 0.46, 0), Vector3(0.52, 0.11, 0.14), STONE * 1.2, Basis(Vector3.BACK, TAU * i / 6.0))
	wall.slab(Vector3(0, 5.55, 0.10), Vector3(nave.x, 0.22, 0.34), STONE * 1.1)
	# Two flat steps.
	for i: int in 2:
		wall.block(Vector3(0, -0.30 - i * 0.16, 0.9 + i * 0.4), Vector3(4.6 + i * 0.8, 0.46, 1.8 + i * 0.8), _site.shade(STONE, 0.08))


func _tower(foot: Vector3, wide: float) -> void:
	const HIGH: float = 27.0
	const POINT: float = 21.0
	var levels: Array[float] = [7.4, 13.8, 20.0, HIGH]
	var half: float = wide * 0.5
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var wall: HouseBrush = _brush.seen_from(Transform3D(turn, foot + turn.z * half))
		var low: float = -FOOT
		for i: int in levels.size():
			var holes: Array[WallHole] = []
			if i == 3:
				for x: float in [-1.25, 1.25]:
					holes.append(WallHole.make(x, low + 1.5, 1.25, 4.1, 1.05))
			elif i > 0 or side % 2 == 0:
				holes.append(WallHole.make(0.0, low + 2.3 + (FOOT if i == 0 else 0.0), 0.42, 1.9, 0.38))
			wall.wall(-half, half, low, levels[i], 0.0, holes, 0.6, STONE * 0.94, STONE * 0.7)
			for hole: WallHole in holes:
				wall.stone_frame(hole, 0.0, STONE * 1.25, 0.22)
				if i == 3:
					# Slanting boards keep the rain off the bells.
					for k: int in 7:
						wall.trim(Vector3(hole.x, hole.y + 0.3 + k * 0.52, -0.42), Vector3(hole.w - 0.05, 0.06, 0.5), BuildingParts.OLD_LOG, Basis(Vector3.RIGHT, 0.65))
				wall.sheet(hole.x - hole.w * 0.6, hole.y, hole.x + hole.w * 0.6, hole.top(), -0.62, BuildingParts.DARK * 0.25)
			wall.slab(Vector3(0, levels[i], 0.10), Vector3(wide + 0.5, 0.32, 0.42), STONE * 1.2)
			low = levels[i]
		wall.slab(Vector3(0, -0.7, 0.10), Vector3(wide + 0.45, 3.4, 0.35), STONE)
		# Strong corner stones.
		for x: float in [-1.0, 1.0]:
			for i: int in int(HIGH / 0.66):
				var long: float = 0.95 if (i + side) % 2 == 0 else 0.55
				wall.ashlar(Vector3(x * (half - long * 0.5 + 0.03), 0.36 + i * 0.66, 0.02), Vector3(long, 0.63, 0.10), _site.shade(STONE * 1.18, 0.12))
		# A steep little gable above each side carries the foot of the spire.
		_site.gable(_place * (foot + turn * Vector3(-half, HIGH + 0.1, half)), _place * (foot + turn * Vector3(half, HIGH + 0.1, half)), _place * (foot + turn * Vector3(0, HIGH + 4.3, half)), _place.basis * turn.z, STONE)
		_site.gable(_place * (foot + turn * Vector3(half, HIGH + 0.1, half)), _place * (foot + turn * Vector3(-half, HIGH + 0.1, half)), _place * (foot + turn * Vector3(0, HIGH + 4.3, half)), _place.basis * -turn.z, STONE)
		for x: float in [-1.0, 1.0]:
			_site.roof(_place * (foot + turn * Vector3(x * (half + 0.12), HIGH - 0.02, half + 0.2)), _place * (foot + turn * Vector3(x * (half + 0.12), HIGH - 0.02, 0.0)), _place * (foot + turn * Vector3(0, HIGH + 4.45, 0.0)), _place * (foot + turn * Vector3(0, HIGH + 4.45, half + 0.2)), TownParts.OLD_TILE)
	var top: Vector3 = _place * (foot + Vector3(0, HIGH + 0.6, 0))
	TownParts.spire(_site.base, top - _site.origin, half * 1.04, POINT, 8, TownParts.OLD_TILE * Color(0.85, 0.85, 0.85, 1.0), _place.basis.get_euler().y + PI / 8.0)
	_site.block(top + Vector3.UP * (POINT + 0.7), Vector3(0.10, 2.2, 0.10), BuildingParts.DARK)
	_site.block(top + Vector3.UP * (POINT + 1.2), Vector3(0.75, 0.10, 0.10), BuildingParts.DARK, _place.basis)
	_site.solid(_place * (foot + Vector3(0, HIGH * 0.5 - 1.5, 0)), Vector3(wide + 0.4, HIGH + 3.0, wide + 0.4), _place.basis)


## Small wooden bell turret, as the begging orders built it.
func _ridge_turret(z: float) -> void:
	var foot: Vector3 = _place * Vector3(0, nave.y + _half * 1.45 - 0.9, z)
	_site.block(foot + Vector3.UP * 1.5, Vector3(1.7, 3.4, 1.7), BuildingParts.PLANK, _place.basis)
	for side: int in 4:
		var turn: Basis = _place.basis * Basis(Vector3.UP, side * PI * 0.5)
		_site.block(foot + Vector3.UP * 2.3 + turn.z * 0.84, Vector3(0.7, 1.2, 0.08), BuildingParts.DARK * 0.4, turn)
	TownParts.spire(_site.base, foot + Vector3.UP * 3.15 - _site.origin, 1.55, 6.2, 8, TownParts.OLD_TILE, _place.basis.get_euler().y)
