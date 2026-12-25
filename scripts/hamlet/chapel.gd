class_name Chapel
extends Node3D
## Small whitewashed chapel of field stones with a bell turret. With `can_enter` the door
## opens and a KitNave is built behind it as soon as somebody comes near.

const WALL_HEIGHT: float = 3.0
const ROOF_RISE: float = 2.9
const BASE: float = 0.35
## Porch over the door.
const WIDE: float = 2.3
const DEEP: float = 1.5
const WALL_THICK: float = 0.42
const DETAIL_REACH: float = 90.0
const LIME := Color(0.700, 0.640, 0.520, 1.0)
const FRAME := Color(0.390, 0.360, 0.295, 1.0)

const DOOR := Vector2(1.18, 2.12)
const VAULT: float = 1.5              ## the vault rises so far above the walls

var size := Vector2(5.4, 8.0)
var can_enter: bool = false
var luck: int = 5
## 1 = the coat of plaster is whole; a little less = some of it has fallen.
var kept: float = 0.98

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _fine := MeshSketch.new()
var _near := MeshSketch.new()
var _snow := MeshSketch.new()
var _brush := HouseBrush.new()
var _inner_walls: Array[Dictionary] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 5
	for sketch: MeshSketch in [_sketch, _near, _fine]:
		sketch.begin_house(0.0, kept, true)
	_brush.base = _sketch
	_brush.near = _near
	_brush.fine = _near
	_brush.rng = _rng
	var top: float = BASE + WALL_HEIGHT
	_build_walls(top)
	BuildingParts.build_foundation(self, _sketch, size + Vector2(0.24, 0.24), BASE, _rng)
	_build_roof(top)
	_build_turret(top + ROOF_RISE)
	_build_porch()
	BuildingParts.add_mesh(self, _sketch)
	BuildingParts.add_fine(self, _fine, DETAIL_REACH)
	BuildingParts.add_mesh(self, _near).visibility_range_end = DETAIL_REACH
	RoofSnow.add_to(self, _snow, Vector3.ZERO)
	_build_collision()
	if can_enter:
		_open()


func _build_collision() -> void:
	var body := StaticBody3D.new()
	if can_enter:
		_add_hollow(body)
	else:
		BuildingParts.add_box(body, Vector3(0, 2.0, 0), Vector3(size.x, 6.0, size.y))
	for side: float in [-1.0, 1.0]:
		BuildingParts.add_box(body, Vector3(side * WIDE * 0.5, 1.3, size.y * 0.5 + DEEP - 0.15), Vector3(0.15, 2.6, 0.15))
	# A ramp over the steps: level at the door, then down at their slope.
	var front: float = size.y * 0.5
	BuildingParts.add_box(body, Vector3(0, 0.1, front + 0.4), Vector3(1.8, 0.2, 0.8))
	BuildingParts.add_box(body, Vector3(0, -0.29, front + 1.44), Vector3(1.9, 0.2, 1.5), Basis(Vector3.RIGHT, 0.535))
	add_child(body)


## Walls with a gap for the door, floor, and the roof over the vault.
func _add_hollow(body: StaticBody3D) -> void:
	var half: Vector2 = size * 0.5
	var top: float = BASE + WALL_HEIGHT
	const HIGHEST: float = 5.0
	BuildingParts.add_box(body, Vector3(0, BASE - 0.675, 0), Vector3(size.x, 1.35, size.y))
	for side: float in [-1.0, 1.0]:
		BuildingParts.add_box(body, Vector3(side * (half.x - WALL_THICK * 0.5), (BASE + top) * 0.5, 0), Vector3(WALL_THICK, top - BASE, size.y))
		var beside: float = half.x - DOOR.x * 0.5
		BuildingParts.add_box(body, Vector3(side * (DOOR.x * 0.5 + beside * 0.5), (BASE + top) * 0.5, half.y - WALL_THICK * 0.5), Vector3(beside, top - BASE, WALL_THICK))
		# The slopes of the roof, a good way outside the vault.
		var slope: float = atan2(ROOF_RISE, half.x)
		var long: float = Vector2(half.x, ROOF_RISE).length()
		BuildingParts.add_box(body, Vector3(side * half.x * 0.5, top + ROOF_RISE * 0.5 + 0.06, 0), Vector3(long, 0.12, size.y), Basis(Vector3.BACK, -side * slope))
		BuildingParts.add_box(body, Vector3(0, (top + HIGHEST) * 0.5, side * (half.y - WALL_THICK * 0.5)), Vector3(size.x * 0.55, HIGHEST - top, WALL_THICK))
	BuildingParts.add_box(body, Vector3(0, (BASE + top) * 0.5, -half.y + WALL_THICK * 0.5), Vector3(size.x, top - BASE, WALL_THICK))
	BuildingParts.add_box(body, Vector3(0, (BASE + DOOR.y + top) * 0.5, half.y - WALL_THICK * 0.5), Vector3(DOOR.x, top - BASE - DOOR.y, WALL_THICK))


func inner_size() -> Vector3:
	return Vector3(size.x - WALL_THICK * 2.0, WALL_HEIGHT, size.y - WALL_THICK * 2.0)


func _open() -> void:
	var hinge := Node3D.new()
	hinge.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-DOOR.x * 0.5 - 0.04, BASE, size.y * 0.5 - WALL_THICK - 0.05))
	var leaf := SwingDoor.new()
	leaf.width = DOOR.x + 0.08
	leaf.height = DOOR.y + 0.04
	leaf.strong = true
	hinge.add_child(leaf)
	add_child(hinge)
	var within := NearPart.new()
	within.name = "Within"
	within.position = Vector3(0, BASE, 0)
	within.make = _make_nave
	add_child(within)


func _make_nave() -> Node3D:
	var nave := KitNave.new()
	nave.room = inner_size()
	nave.vault = VAULT
	nave.walls = _inner_walls
	nave.luck = luck
	nave.bell = bell_position() - Vector3(0, BASE, 0)
	nave.name = "Nave"
	return nave


## Where the bell hangs, in local coordinates.
func bell_position() -> Vector3:
	return Vector3(0, BASE + WALL_HEIGHT + ROOF_RISE + 0.9, size.y * 0.28)


func _build_walls(top: float) -> void:
	for side: int in 4:
		var wall: HouseBrush = _brush.seen_from(Transform3D(Basis(Vector3.UP, [0.0, PI, -PI * 0.5, PI * 0.5][side]), Vector3.ZERO))
		var wide: float = size.x if side < 2 else size.y
		var out: float = (size.y if side < 2 else size.x) * 0.5
		var holes: Array[WallHole] = []
		if side == 0:
			holes.append(WallHole.make(0.0, BASE, 1.18, 2.12, 0.59))
		elif side > 1:
			for x: float in [-1.5, 1.3]:
				holes.append(WallHole.make(x * (-1.0 if side == 2 else 1.0), BASE + 1.32, 0.44, 1.02, 0.22))
			if holes[0].x > holes[1].x:
				holes.reverse()
		wall.gloom(0.0, 0.6 if side > 1 else 0.0, top - 0.8, top)
		wall.wall(-wide * 0.5, wide * 0.5, BASE - 0.02, top, out, holes, WALL_THICK, LIME, LIME * Color(0.86, 0.86, 0.86, 1.0))
		var inner: Array[WallHole] = []
		for hole: WallHole in holes:
			inner.append(WallHole.make(hole.x, hole.y - BASE, hole.w, hole.h, hole.rise))
		_inner_walls.append({"turn": wall.at.basis, "out": out - WALL_THICK, "holes": inner})
		for hole: WallHole in holes:
			if side == 0:
				_build_door(wall, hole, out)
			else:
				_build_window(wall, hole, out)
		TownGroundFloor.quoins(wall, wide, BASE + 0.02, top - 0.1, out, FRAME)
		if side < 2:
			_build_gable(wall, top, out, side == 0)
	_sketch.set_gloom(0.0)
	_near.set_gloom(0.0)


func _build_gable(wall: HouseBrush, top: float, out: float, front: bool) -> void:
	const ROWS: int = 3
	wall.gloom(0.0, 0.5, top + 1.0, top + ROOF_RISE)
	# Set back by a finger and reaching below the edge of the wall, so no slit shows.
	var z: float = out - 0.02
	var half: float = size.x * 0.5
	for row: int in ROWS:
		var a: float = float(row) / ROWS
		var b: float = float(row + 1) / ROWS
		var low: float = top + ROOF_RISE * a - (0.08 if row == 0 else 0.0)
		var high: float = top + ROOF_RISE * b
		for side: float in [-1.0, 1.0]:
			wall.face(_sketch, Vector3(0, low, z), Vector3(side * half * (1.0 - a), low, z), Vector3(side * half * (1.0 - b), high, z), Vector3(0, high, z), Vector3.BACK, LIME)
	if front:
		# A slit that lets air under the roof.
		wall.slab(Vector3(0, top + 1.35, z + 0.005), Vector3(0.20, 0.52, 0.03), BuildingParts.DARK * 0.5)
		wall.stone_frame(WallHole.make(0.0, top + 1.09, 0.20, 0.52), z, FRAME, 0.13)


func _build_door(wall: HouseBrush, hole: WallHole, out: float) -> void:
	var deep: float = out - 0.24
	if not can_enter:
		_shut(wall, hole, deep)
	wall.stone_frame(hole, out, FRAME, 0.27)
	# Worn steps; they go down as far as the slope may need.
	for i: int in 5:
		wall.slab(Vector3(_rng.randf_range(-0.03, 0.03), -0.30 - i * 0.19, out + 0.4 + i * 0.16), Vector3(1.75 + i * 0.12, 1.0, 0.8 + i * 0.32), StoneWork.tone(FRAME, _rng, 0.14))


func _shut(wall: HouseBrush, hole: WallHole, deep: float) -> void:
	wall.sheet(hole.left() - 0.05, hole.y, hole.right() + 0.05, hole.top() + 0.05, deep - 0.03, BuildingParts.DARK * 0.5)
	for i: int in 5:
		wall.slab(Vector3((i - 2) * 0.237, hole.y + hole.h * 0.5, deep), Vector3(0.230, hole.h, 0.06), wall.shade(BuildingParts.PLANK * 0.85, 0.22))
	for y: float in [0.42, 1.38]:
		wall.trim(Vector3(-0.06, hole.y + y, deep + 0.04), Vector3(0.98, 0.07, 0.025), BuildingParts.DARK)
	wall.trim(Vector3(0.42, hole.y + 0.98, deep + 0.05), Vector3(0.06, 0.15, 0.05), BuildingParts.DARK * 1.5)


func _build_window(wall: HouseBrush, hole: WallHole, out: float) -> void:
	wall.base.box(wall.at * Vector3(hole.x, hole.y + hole.h * 0.5, out - 0.30), Vector3(hole.w + 0.04, hole.h + 0.04, 0.02), Color(0.05, 0.05, 0.35, HouseBrush.PANE_ALPHA), wall.at.basis, MeshSketch.FRONT_ONLY)
	for y: float in [0.3, 0.62]:
		wall.stick(Vector3(hole.left() - 0.03, hole.y + hole.h * y, out - 0.24), Vector3(hole.right() + 0.03, hole.y + hole.h * y, out - 0.24), 0.011, BuildingParts.DARK, 5)
	wall.stone_frame(hole, out, FRAME, 0.15)
	StoneWork.block(wall.fine, wall.at * Transform3D(Basis.IDENTITY, Vector3(0, 0, out)), Vector2(hole.left() - 0.2, hole.y - 0.13), Vector2(hole.right() + 0.21, hole.y - 0.12),
			Vector2(hole.right() + 0.19, hole.y), Vector2(hole.left() - 0.19, hole.y), 0.10, StoneWork.tone(FRAME, _rng, 0.1))


## Steep shingle roof, ridge along z.
func _build_roof(top: float) -> void:
	var slope: float = atan2(ROOF_RISE, size.x * 0.5)
	var boards := Shingles.new(_sketch, _snow, _rng, _fine)
	boards.course = 0.30
	boards.widths = Vector2(0.12, 0.23)
	boards.sag = 0.09
	boards.color = BuildingParts.SHINGLE * Color(0.92, 0.94, 1.0, 1.0)
	boards.draw(Vector3(0, top + ROOF_RISE + 0.06, 0), Basis.IDENTITY, slope, size.x * 0.5 / cos(slope) + 0.45, size.y + 0.64)
	# Rafter ends under the eaves.
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, -side * slope)
		for i: int in 11:
			var z: float = (i / 10.0 - 0.5) * (size.y - 0.3)
			_near.box(Vector3(side * size.x * 0.5, top - 0.06, z) + turn * Vector3(side * 0.18, 0, 0), Vector3(0.44, 0.12, 0.10), BuildingParts.shade(BuildingParts.LOG, _rng), turn)


func _build_turret(ridge: float) -> void:
	var z: float = size.y * 0.28
	for x: float in [-0.42, 0.42]:
		for dz: float in [-0.42, 0.42]:
			_sketch.box(Vector3(x, ridge + 0.45, z + dz), Vector3(0.12, 2.0, 0.12), BuildingParts.LOG)
	# Boarded foot that reaches below the slopes of the roof.
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			var at: float = (i - 1.5) * 0.225
			_sketch.box(Vector3(side * 0.44, ridge - 0.12, z + at), Vector3(0.04, 1.05, 0.22), BuildingParts.shade(BuildingParts.PLANK * 0.85, _rng, 0.2))
			_sketch.box(Vector3(at, ridge - 0.12, z + side * 0.46), Vector3(0.22, 1.05, 0.04), BuildingParts.shade(BuildingParts.PLANK * 0.85, _rng, 0.2))
	_sketch.box(Vector3(0, ridge + 0.39, z), Vector3(0.86, 0.03, 0.86), BuildingParts.PLANK * 0.7)
	_sketch.box(Vector3(0, ridge + 1.38, z), Vector3(0.9, 0.1, 0.1), BuildingParts.LOG)
	var bronze := Color(0.16, 0.115, 0.05, 0.0)
	_sketch.stick(Vector3(0, ridge + 0.72, z), Vector3(0, ridge + 0.86, z), 0.26, 0.17, 12, bronze, true)
	_sketch.stick(Vector3(0, ridge + 0.86, z), Vector3(0, ridge + 1.16, z), 0.17, 0.12, 12, bronze)
	_sketch.stick(Vector3(0, ridge + 1.16, z), Vector3(0, ridge + 1.34, z), 0.12, 0.02, 12, bronze)
	# Pointed cap with a flared foot, shingled, and an iron cross.
	var y: float = ridge + 1.40
	var rings: Array[Vector2] = [Vector2(0.66, 0.0), Vector2(0.44, 0.30), Vector2(0.25, 0.74), Vector2(0.03, 1.36)]
	var color: Color = BuildingParts.SHINGLE
	for i: int in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * i)
		_sketch.grain = Vector3.ZERO
		for ring: int in 3:
			var a: Vector2 = rings[ring]
			var b: Vector2 = rings[ring + 1]
			var place := Vector3(0, y, z)
			_sketch.quad(place + turn * Vector3(-a.x, a.y, a.x), place + turn * Vector3(-b.x, b.y, b.x), place + turn * Vector3(b.x, b.y, b.x), place + turn * Vector3(a.x, a.y, a.x), Color(0.225, 0.165, 0.108, 0.5))
			if ring == 0:
				_snow_cap(place, turn, a, b)
	_sketch.quad(Vector3(-0.66, y, z - 0.66), Vector3(-0.66, y, z + 0.66), Vector3(0.66, y, z + 0.66), Vector3(0.66, y, z - 0.66), color * 0.6)
	var tip := Vector3(0, y + 1.33, z)
	_sketch.box(tip + Vector3(0, 0.25, 0), Vector3(0.05, 0.75, 0.05), BuildingParts.DARK)
	_sketch.box(tip + Vector3(0, 0.38, 0), Vector3(0.36, 0.05, 0.05), BuildingParts.DARK)


func _snow_cap(place: Vector3, turn: Basis, a: Vector2, b: Vector2) -> void:
	RoofSnow.patch(_snow, place + turn * Vector3(-a.x, a.y, a.x), place + turn * Vector3(a.x, a.y, a.x), place + turn * Vector3(b.x, b.y, b.x), place + turn * Vector3(-b.x, b.y, b.x), true, false, false, true)


## Small shingle roof on two posts that keeps the rain off the door.
func _build_porch() -> void:
	const RISE: float = 0.95
	const TOP: float = 2.68
	var front: float = size.y * 0.5
	for side: float in [-1.0, 1.0]:
		var x: float = side * WIDE * 0.5
		_sketch.hewn(Vector3(x, 1.3, front + DEEP - 0.15), Vector3(0.16, 2.6, 0.16), BuildingParts.LOG, Basis.IDENTITY, MeshSketch.ALL_FACES, _rng, 0.012, 0.7)
		StoneWork.boulder(_sketch, Transform3D(Basis(Vector3.UP, side), Vector3(x, -0.12, front + DEEP - 0.15)), Vector3(0.44, 0.52, 0.40), _rng, FRAME)
		_sketch.hewn(Vector3(x, 2.62, front + DEEP * 0.5), Vector3(0.15, 0.16, DEEP + 0.1), BuildingParts.LOG, Basis.IDENTITY, MeshSketch.ALL_FACES, _rng)
		# Curved arms between post and beam.
		_brush.at = Transform3D(Basis.IDENTITY, Vector3(0, 0, front + DEEP - 0.11))
		_brush.bent(Vector2(x - side * 0.05, 2.02), Vector2(side * (WIDE * 0.5 - 0.55), 2.55), side * 0.07, 0.0, 0.11, BuildingParts.LOG)
	_brush.at = Transform3D.IDENTITY
	_sketch.hewn(Vector3(0, 2.63, front + DEEP - 0.14), Vector3(WIDE + 0.4, 0.17, 0.17), BuildingParts.LOG, Basis.IDENTITY, MeshSketch.ALL_FACES, _rng)
	var slope: float = atan2(RISE, WIDE * 0.5)
	var boards := Shingles.new(_sketch, _snow, _rng, _fine)
	boards.course = 0.28
	boards.widths = Vector2(0.12, 0.23)
	boards.draw(Vector3(0, TOP + RISE + 0.05, front + DEEP * 0.5 + 0.10), Basis.IDENTITY, slope, WIDE * 0.5 / cos(slope) + 0.25, DEEP + 0.22)
	# Boards close its small gable.
	for i: int in 9:
		var x: float = (i - 4) * 0.245
		var high: float = RISE * (1.0 - (absf(x) + 0.12) / (WIDE * 0.5)) - 0.02
		if high > 0.05:
			_sketch.box(Vector3(x, TOP + 0.03 + high * 0.5, front + DEEP - 0.12), Vector3(0.238, high, 0.035), BuildingParts.shade(BuildingParts.PLANK * 0.9, _rng, 0.2))
