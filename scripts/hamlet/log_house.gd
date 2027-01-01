class_name LogHouse
extends Node3D
## Log building on a stone base with a low weighted roof. The gable looks to
## the front (local +z). Houses, barns and the inn differ only in the values.

enum Wall { FRONT, BACK, LEFT, RIGHT }

const LOG_SIZE: float = 0.25
const DETAIL_REACH: float = 90.0

var size := Vector2(7.0, 7.0)     ## width (x) and depth (z)
var base_height: float = 0.4      ## top of the stone base = floor level
var wall_height: float = 2.5
var roof_rise: float = 1.5
var eaves: float = 0.9
var wood := BuildingParts.LOG
## Holes in the walls: {side, at, width, bottom, height, kind}. `at` runs to the
## right (front, back: +x; left, right: +z) from the middle of the wall.
## kind: "door", "gate", "window", "lit" (window that glows in the evening).
var openings: Array[Dictionary] = []
## Hollow houses can be entered: windows and doors are real holes.
var hollow: bool = false
## Height of a gallery floor along both eaves, 0 = none.
var gallery_height: float = 0.0
var woodpile: bool = true
## The gallery also runs along the front, under the gable.
var front_gallery: bool = false
## How far the roof stands out over the gables, and how much its ridge sags.
var gable_overhang: float = 0.95
var sag: float = 0.16
## Lived in: tools on the walls, bundles of herbs, a boarded gable. Not for barns.
var dressed: bool = true
## Benches, barrels, tools and a ladder around the house.
var has_things: bool = true
var shutter := BuildingParts.PLANK
## Smoke seeps through the roof. These houses have no chimney.
var smoke: bool = false
var lit_from: float = 18.2
var lit_until: float = 21.5
var build_seed: int = 1

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _near := MeshSketch.new()
var _fine := MeshSketch.new()
var _green := MeshSketch.new()
var _snow := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = build_seed
	add_child(_body)
	for sketch: MeshSketch in [_sketch, _near, _fine]:
		sketch.begin_house(0.0, _rng.randf())
	_shade_eaves()
	_build_base()
	for side: Wall in Wall.values():
		_build_wall(side)
	_build_gables()
	_sketch.set_gloom(0.0)
	BuildingParts.weighted_roof(_sketch, size.x, size.y, base_height + wall_height, roof_rise, eaves, gable_overhang, _rng, sag, _snow, _fine)
	_shade_eaves()
	for opening: Dictionary in openings:
		_build_opening(opening)
	if gallery_height > 0.0:
		_build_gallery(-1.0)
		_build_gallery(1.0)
	if front_gallery:
		_build_front_gallery()
	LogHouseTrim.new().draw(self, _sketch, _near, _green, _rng)
	if woodpile:
		_build_woodpile()
	if smoke:
		var cloud := RoofSmoke.new()
		cloud.position = Vector3(size.x * 0.12, base_height + wall_height + roof_rise, -size.y * 0.2)
		add_child(cloud)
	if not hollow:
		BuildingParts.add_box(_body, Vector3(0, (base_height + wall_height) * 0.5 - 0.5, 0), Vector3(size.x + 0.4, base_height + wall_height + 1.0, size.y + 0.4))
	RoofSolid.add(_body, _sketch, Transform3D.IDENTITY, Ahead.placed(self))
	BuildingParts.add_mesh(self, _sketch)
	BuildingParts.add_fine(self, _fine, DETAIL_REACH)
	if not _near.is_empty():
		BuildingParts.add_mesh(self, _near).visibility_range_end = DETAIL_REACH
	RoofSnow.add_to(self, _snow, Vector3.ZERO)
	if not _green.is_empty():
		add_child(BuildingParts.leaf_instance(_green.commit(), Vector3.ZERO, DETAIL_REACH))


## The wall lies in the shade of the roof towards its top.
func _shade_eaves() -> void:
	var top: float = base_height + wall_height
	for sketch: MeshSketch in [_sketch, _near, _fine]:
		sketch.set_gloom(0.0, 0.62, top - 1.3, top + 0.1)


func _along(side: Wall) -> Vector3:
	return Vector3.RIGHT if side <= Wall.BACK else Vector3.BACK


func _outward(side: Wall) -> Vector3:
	return [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT][side]


func _length(side: Wall) -> float:
	return size.x if side <= Wall.BACK else size.y


## Middle of a wall at floor level zero.
func _wall_center(side: Wall) -> Vector3:
	return _outward(side) * (size.y if side <= Wall.BACK else size.x) * 0.5


## Box given along the wall, up, and across the wall.
func _wall_box(side: Wall, center: Vector3, long: float, high: float, thick: float, color: Color) -> void:
	var box: Vector3 = _along(side) * long + Vector3.UP * high + _outward(side).abs() * thick
	if long > 1.0 and high > 0.05:
		_sketch.hewn(center, box, color, Basis.IDENTITY, MeshSketch.ALL_FACES, _rng, 0.011, 1.4 if color.a < 0.3 else 0.45)
	else:
		_sketch.box(center, box, color)


func _build_base() -> void:
	BuildingParts.build_foundation(self, _sketch, size + Vector2(0.3, 0.3), base_height, _rng)


func _build_wall(side: Wall) -> void:
	var half: float = _length(side) * 0.5 + 0.35
	# Wall walls sit half a log higher, so the corners interlock.
	var lift: float = LOG_SIZE * 0.4 if side > Wall.BACK else 0.0
	for i: int in int(wall_height / LOG_SIZE):
		var y: float = base_height + (i + 0.5) * LOG_SIZE + lift
		var color: Color = BuildingParts.shade(wood, _rng, 0.18)
		for piece: Vector2 in _solid_pieces(side, y, half):
			# No two logs end at the same place.
			var ends := Vector2(_rng.randf_range(-0.05, 0.06) if piece.x == -half else 0.0, _rng.randf_range(-0.06, 0.05) if piece.y == half else 0.0)
			piece += ends
			_wall_box(side, _wall_center(side) + _along(side) * (piece.x + piece.y) * 0.5 + Vector3.UP * y,
					piece.y - piece.x, LOG_SIZE * 0.94, LOG_SIZE, color)
			# Moss and clay between the logs keep light and wind out.
			_wall_box(side, _wall_center(side) + _along(side) * (piece.x + piece.y) * 0.5 + Vector3.UP * (y + LOG_SIZE * 0.5),
					minf(piece.y - piece.x, _length(side)), LOG_SIZE * 0.2, LOG_SIZE * 0.7, BuildingParts.DARK)
			if i == 0:
				_wall_box(side, _wall_center(side) + _along(side) * (piece.x + piece.y) * 0.5 + Vector3.UP * (y - LOG_SIZE * 0.6),
						minf(piece.y - piece.x, _length(side)), LOG_SIZE * 0.6, LOG_SIZE * 0.8, BuildingParts.DARK)
	if hollow:
		_build_wall_collision(side)


## Parts of a log at height y that no opening cuts away.
func _solid_pieces(side: Wall, y: float, half: float) -> Array[Vector2]:
	var pieces: Array[Vector2] = [Vector2(-half, half)]
	if not hollow:
		return pieces
	for opening: Dictionary in openings:
		if opening.side != side or y < base_height + opening.bottom or y > base_height + opening.bottom + opening.height:
			continue
		var from: float = opening.at - opening.width * 0.5
		var to: float = opening.at + opening.width * 0.5
		var cut: Array[Vector2] = []
		for piece: Vector2 in pieces:
			if to <= piece.x or from >= piece.y:
				cut.append(piece)
				continue
			if from > piece.x:
				cut.append(Vector2(piece.x, from))
			if to < piece.y:
				cut.append(Vector2(to, piece.y))
		pieces = cut
	return pieces


## Solid wall with a gap for each door. Windows stay closed for bodies.
func _build_wall_collision(side: Wall) -> void:
	var from: float = -_length(side) * 0.5 - 0.12
	var doors: Array[Dictionary] = openings.filter(func(o: Dictionary) -> bool: return o.side == side and o.kind == "door")
	doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	var middle: float = base_height + wall_height * 0.5
	for door: Dictionary in doors:
		_add_wall_block(side, from, door.at - door.width * 0.5, middle, wall_height)
		var lintel: float = wall_height - door.height
		_add_wall_block(side, door.at - door.width * 0.5, door.at + door.width * 0.5, base_height + wall_height - lintel * 0.5, lintel)
		from = door.at + door.width * 0.5
	_add_wall_block(side, from, _length(side) * 0.5 + 0.12, middle, wall_height)


func _add_wall_block(side: Wall, from: float, to: float, y: float, high: float) -> void:
	BuildingParts.add_box(_body, _wall_center(side) + _along(side) * (from + to) * 0.5 + Vector3.UP * y,
			_along(side) * (to - from) + Vector3.UP * high + _outward(side).abs() * 0.28)


func _build_gables() -> void:
	var top: float = base_height + wall_height
	for side: Wall in [Wall.FRONT, Wall.BACK]:
		for i: int in int(roof_rise / LOG_SIZE):
			var y: float = (i + 0.5) * LOG_SIZE
			var long: float = size.x * (1.0 - y / roof_rise)
			_wall_box(side, _wall_center(side) + Vector3.UP * (top + y), long, LOG_SIZE * 0.94, LOG_SIZE * 0.8, BuildingParts.shade(wood, _rng))


func _build_opening(opening: Dictionary) -> void:
	var side: Wall = opening.side
	var out: Vector3 = _outward(side)
	var center: Vector3 = _wall_center(side) + _along(side) * float(opening.at) \
			+ Vector3.UP * (base_height + opening.bottom + opening.height * 0.5)
	var w: float = opening.width
	var h: float = opening.height
	var face: Vector3 = center + out * 0.13
	# Frame, thick enough to line the hole in hollow walls.
	var depth: float = 0.36 if hollow else 0.12
	var frame_at: Vector3 = center if hollow else face
	for end: float in [-1.0, 1.0]:
		# The posts stand between sill and lintel, a door's on the floor.
		var tall: float = h - 0.02 if opening.kind == "door" else h - 0.04
		_wall_box(side, frame_at + _along(side) * end * (w * 0.5 + 0.03) + Vector3.UP * (tall - h + 0.04) * -0.5, 0.12, tall, depth, BuildingParts.shade(BuildingParts.PLANK, _rng))
		if end > 0.0 or opening.kind != "door":
			_wall_box(side, frame_at + Vector3.UP * end * (h * 0.5 + 0.04), w + 0.2, 0.12, depth + 0.03, BuildingParts.shade(BuildingParts.PLANK, _rng))
	match opening.kind:
		"door", "gate":
			if not hollow:
				_wall_box(side, center + out * 0.10, w, h, 0.02, BuildingParts.DARK * 0.6)
				var boards: int = int(w / 0.24)
				for i: int in boards:
					_wall_box(side, face + _along(side) * ((i + 0.5) / boards - 0.5) * w, w / boards - 0.015, h, 0.07, BuildingParts.shade(BuildingParts.PLANK, _rng, 0.3))
			_build_steps(side, opening)
		"window", "lit":
			if hollow:
				# Two bars and an open shutter instead of glass.
				_wall_box(side, center, 0.05, h, 0.05, BuildingParts.DARK)
				_wall_box(side, center, w, 0.05, 0.02, BuildingParts.DARK)
			else:
				_wall_box(side, face, 0.05, h, 0.06, BuildingParts.DARK)
				_wall_box(side, face, w, 0.05, 0.03, BuildingParts.DARK)
				_add_glow(side, face + out * 0.01, opening)
			for end: float in [-1.0, 1.0]:
				# No room for a shutter between two windows that stand close.
				if openings.any(func(o: Dictionary) -> bool: return o != opening and o.side == side and absf(o.bottom - opening.bottom) < 0.8 and signf(o.at - opening.at) == end and absf(o.at - opening.at) < 2.0 * w + 0.3):
					continue
				_wall_box(side, face + out * 0.05 + _along(side) * end * (w * 0.75 + 0.10), w * 0.5, h + 0.1, 0.045, BuildingParts.shade(shutter if dressed else BuildingParts.PLANK, _rng, 0.12))


func _add_glow(side: Wall, at: Vector3, opening: Dictionary) -> void:
	var glow := WindowGlow.new()
	glow.size = Vector2(opening.width, opening.height)
	glow.position = at
	glow.rotation.y = atan2(_outward(side).x, _outward(side).z)
	glow.lit_from = lit_from
	glow.lit_until = lit_until
	glow.casts_light = opening.kind == "lit"
	add_child(glow)


## Stone steps to look at, a smooth ramp to walk on.
func _build_steps(side: Wall, opening: Dictionary) -> void:
	const RUN: float = 1.3
	var out: Vector3 = _outward(side)
	var foot: Vector3 = _wall_center(side) + _along(side) * float(opening.at) + out * 0.13
	var steps: int = maxi(ceili(base_height / 0.17), 1)
	for i: int in steps:
		var high: float = base_height * (steps - i) / steps - 0.03
		_wall_box(side, foot + out * (0.3 + 0.32 * i) + Vector3.UP * (high * 0.5 - 0.2), opening.width + 0.5 + 0.07 * i, high + 0.4, 0.6 if i == 0 else 0.34, StoneWork.tone(BuildingParts.STONE, _rng, 0.15))
	if hollow:
		var a: Vector3 = _along(side) * (opening.width * 0.5 + 0.2)
		var points := PackedVector3Array()
		for end: Vector3 in [-a, a]:
			for p: Vector3 in [Vector3.DOWN * 0.5, Vector3.UP * base_height, out * 0.4 + Vector3.UP * base_height, out * (RUN + 0.3) + Vector3.DOWN * 0.1, out * (RUN + 0.3) + Vector3.DOWN * 0.5]:
				points.append(foot - out * 0.3 + end + p)
		var shape := CollisionShape3D.new()
		var ramp := ConvexPolygonShape3D.new()
		ramp.points = points
		shape.shape = ramp
		_body.add_child(shape)


## Covered gallery under the eaves, as on the old gable houses.
func _build_gallery(end: float) -> void:
	var x: float = end * (size.x * 0.5 + 0.55)
	var y: float = base_height + gallery_height
	_sketch.box(Vector3(x - end * 0.05, y, 0), Vector3(0.9, 0.08, size.y), BuildingParts.shade(BuildingParts.PLANK, _rng))
	var outer: float = end * (size.x * 0.5 + 1.02)
	var boards: int = int(size.y / 0.3)
	for i: int in boards:
		_sketch.box(Vector3(outer, y + 0.42, ((i + 0.5) / boards - 0.5) * size.y), Vector3(0.04, 0.84, size.y / boards - 0.02), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.3))
	for i: int in 4:
		var z: float = (i / 3.0 - 0.5) * size.y
		_sketch.box(Vector3(outer, y + (wall_height - gallery_height) * 0.4, z), Vector3(0.13, (wall_height - gallery_height) * 0.8 + 0.3, 0.13), BuildingParts.LOG)
		_sketch.box(Vector3(end * (size.x * 0.5 + 0.5), y - 0.12, z), Vector3(1.1, 0.16, 0.14), BuildingParts.LOG)


## Balcony below the gable that joins the galleries at the sides.
func _build_front_gallery() -> void:
	const DEEP: float = 1.0
	var y: float = base_height + gallery_height
	var front: float = size.y * 0.5
	var half: float = size.x * 0.5 + 1.02
	var outer: float = front + DEEP
	_sketch.box(Vector3(0, y, front + DEEP * 0.5 + 0.1), Vector3(half * 2.0 + 0.1, 0.09, DEEP), BuildingParts.shade(BuildingParts.PLANK, _rng))
	_sketch.box(Vector3(0, y - 0.02, outer + 0.09), Vector3(half * 2.0 + 0.2, 0.22, 0.10), BuildingParts.LOG)
	_sketch.box(Vector3(0, y + 0.80, outer - 0.07), Vector3(half * 2.0 + 0.1, 0.11, 0.10), BuildingParts.LOG)
	var boards: int = int(half * 2.0 / 0.27)
	for i: int in boards:
		var x: float = ((i + 0.5) / boards - 0.5) * half * 2.0
		_sketch.box(Vector3(x, y + 0.46 + _rng.randf_range(-0.03, 0.03), outer), Vector3(0.255, 0.92, 0.04), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.25))
	for i: int in 5:
		var x: float = (i / 4.0 - 0.5) * half * 2.0
		var roof: float = base_height + wall_height + roof_rise * (1.0 - absf(x) / (size.x * 0.5)) - 0.12
		_sketch.box(Vector3(x, (y + roof) * 0.5, outer), Vector3(0.15, maxf(roof - y, 1.0), 0.15), BuildingParts.LOG)
		_sketch.box(Vector3(x, y - 0.13, front + DEEP * 0.5), Vector3(0.16, 0.18, DEEP + 0.5), BuildingParts.LOG)


func _build_woodpile() -> void:
	var long: float = size.y * 0.42
	var turn := Basis(Vector3.UP, -PI * 0.5)
	StreetProps.firewood(_near, Transform3D(turn, Vector3(-size.x * 0.5 - 0.45, 0, -size.y * 0.24)), _rng, long, 7)
