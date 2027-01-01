class_name RanftChapel
extends Node3D
## The chapel of 1468: one small room of big felled trees (Waldheim, 1474)
## under a shingle roof, with three altars and paintings. Shape, size and
## direction (choir to the east) are guessed. Can be entered. Local +z = front (west), +x = south.

const THICK: float = 0.26
const COURSE: float = 0.29             ## height of one trunk
const BASE: float = 0.35
const WALL_HEIGHT: float = 2.9
const ROOF_RISE: float = 2.7
const DOOR := Vector2(1.0, 2.0)
## Window through which the cell looks at the altar: place along the back wall,
## height above the floor, width, height. RanftCell cuts the same hole.
const SQUINT := Vector4(0.95, 1.05, 0.46, 0.42)
const FRAME := Color(0.360, 0.335, 0.280, 1.0)
const DETAIL_REACH: float = 70.0

var size := Vector2(5.0, 6.6)

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _fine := MeshSketch.new()
var _snow := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 1468
	for sketch: MeshSketch in [_sketch, _fine]:
		sketch.begin_house(0.0, 0.97, false)
	add_child(_body)
	var half: Vector2 = size * 0.5
	# Holes: from, to along the wall, bottom, top above the floor. Seen from inside to outside.
	_wall(Transform3D(Basis.IDENTITY, Vector3(0, 0, half.y)), size.x, [Vector4(-DOOR.x * 0.5, DOOR.x * 0.5, 0.0, DOOR.y)], true)
	_wall(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -half.y)), size.x,
			[Vector4(-SQUINT.x - SQUINT.z * 0.5, -SQUINT.x + SQUINT.z * 0.5, SQUINT.y, SQUINT.y + SQUINT.w)], true)
	var light: Array[Vector4] = [Vector4(-0.25, 0.25, 1.35, 2.25)]
	_wall(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(half.x, 0, 0)), size.y, light, false)
	_wall(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-half.x, 0, 0)), size.y, light, false)
	BuildingParts.build_foundation(self, _sketch, size + Vector2(0.16, 0.16), BASE, _rng, FRAME)
	_roof()
	_inside()
	_steps()
	RoofSolid.add(_body, _sketch, Transform3D.IDENTITY, global_transform)
	BuildingParts.add_mesh(self, _sketch)
	BuildingParts.add_fine(self, _fine, DETAIL_REACH)
	RoofSnow.add_to(self, _snow, Vector3.ZERO)
	_air()


## A wall of trunks with at most one hole. z = outwards.
func _wall(at: Transform3D, wide: float, holes: Array[Vector4], gable: bool) -> void:
	var hole: Vector4 = holes[0]
	# Trunks cross at the corners and stand out a little. Side walls lie half a trunk higher.
	var y: float = -COURSE * 0.5 if absf(at.basis.z.x) > 0.5 else 0.0
	var end: float = wide * 0.5 + 0.24
	while y < WALL_HEIGHT - 0.01:
		var low: float = maxf(y, 0.0)
		var high: float = minf(y + COURSE, WALL_HEIGHT)
		if high <= hole.z or low >= hole.w:
			_trunk(at, -end, end, low, high)
		else:
			_trunk(at, -end, hole.x, low, high)
			_trunk(at, hole.y, end, low, high)
			_trunk(at, hole.x, hole.y, low, hole.z)
			_trunk(at, hole.x, hole.y, hole.w, high)
		y += COURSE
	_solid(at, -wide * 0.5, hole.x, 0.0, WALL_HEIGHT)
	_solid(at, hole.y, wide * 0.5, 0.0, WALL_HEIGHT)
	_solid(at, hole.x, hole.y, 0.0, hole.z)
	_solid(at, hole.x, hole.y, hole.w, WALL_HEIGHT)
	_frame(at, hole)
	if gable:
		const ROWS: int = 10
		for i: int in ROWS:
			var share: float = 1.0 - (i + 0.5) / ROWS
			_sketch.box(at * Vector3(0, BASE + WALL_HEIGHT + (i + 0.5) * ROOF_RISE / ROWS, -THICK * 0.5), Vector3(wide * share, ROOF_RISE / ROWS - 0.015, THICK), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.16), at.basis)


func _trunk(at: Transform3D, from: float, to: float, low: float, high: float) -> void:
	if high - low > 0.03:
		_sketch.box(at * Vector3((from + to) * 0.5, BASE + (low + high) * 0.5, -THICK * 0.5 + _rng.randf_range(-0.012, 0.012)), Vector3(to - from, high - low - 0.02, THICK), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.18), at.basis)


## A closed piece of wall: what fills the joints, and what stops the player.
func _solid(at: Transform3D, from: float, to: float, low: float, high: float) -> void:
	if to - from < 0.02 or high - low < 0.02:
		return
	var middle: Vector3 = at * Vector3((from + to) * 0.5, BASE + (low + high) * 0.5, -THICK * 0.5)
	var box := Vector3(to - from, high - low, THICK)
	_sketch.box(middle, Vector3(box.x, box.y, THICK * 0.6), BuildingParts.DARK, at.basis)
	BuildingParts.add_box(_body, middle, box, at.basis)


## Hewn beams around a hole.
func _frame(at: Transform3D, hole: Vector4) -> void:
	for x: float in [hole.x - 0.09, hole.y + 0.09]:
		_sketch.box(at * Vector3(x, BASE + (hole.z + hole.w) * 0.5, 0.0), Vector3(0.18, hole.w - hole.z, 0.07), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.15), at.basis)
	_sketch.box(at * Vector3((hole.x + hole.y) * 0.5, BASE + hole.w + 0.10, 0.0), Vector3(hole.y - hole.x + 0.4, 0.20, 0.08), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.15), at.basis)
	if hole.z > 0.1:
		_sketch.box(at * Vector3((hole.x + hole.y) * 0.5, BASE + hole.z - 0.06, 0.02), Vector3(hole.y - hole.x + 0.36, 0.12, 0.12), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.15), at.basis)
		for y: float in [0.33, 0.66]:
			var high: float = BASE + lerpf(hole.z, hole.w, y)
			_fine.stick(at * Vector3(hole.x, high, -0.2), at * Vector3(hole.y, high, -0.2), 0.012, 0.012, 5, BuildingParts.OLD_LOG)
		_fine.stick(at * Vector3((hole.x + hole.y) * 0.5, BASE + hole.z, -0.2), at * Vector3((hole.x + hole.y) * 0.5, BASE + hole.w, -0.2), 0.012, 0.012, 5, BuildingParts.OLD_LOG)


func _roof() -> void:
	var top: float = BASE + WALL_HEIGHT
	var slope: float = atan2(ROOF_RISE, size.x * 0.5)
	var boards := Shingles.new(_sketch, _snow, _rng, _fine)
	boards.course = 0.30
	boards.widths = Vector2(0.12, 0.23)
	boards.sag = 0.05
	boards.draw(Vector3(0, top + ROOF_RISE + 0.08, 0.16), Basis.IDENTITY, slope, size.x * 0.5 / cos(slope) + 0.42, size.y + 0.36)
	# A plain wooden cross on the front gable.
	var tip := Vector3(0, top + ROOF_RISE + 0.10, size.y * 0.5 + 0.22)
	_sketch.box(tip + Vector3(0, 0.36, 0), Vector3(0.07, 0.86, 0.07), BuildingParts.OLD_LOG)
	_sketch.box(tip + Vector3(0, 0.50, 0), Vector3(0.44, 0.07, 0.07), BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, Vector3(0, top + 0.03, 0), Vector3(size.x, 0.06, size.y))


## Floor of slabs, a boarded ceiling, the altar with its painted panels, a bench.
func _inside() -> void:
	var room := Vector2(size.x - THICK * 2.0, size.y - THICK * 2.0)
	for row: int in 7:
		for column: int in 5:
			var slab := Vector2(room.x / 5.0, room.y / 7.0)
			_sketch.box(Vector3((column - 2) * slab.x, BASE - 0.03 + _rng.randf_range(-0.006, 0.006), (row - 3) * slab.y), Vector3(slab.x - 0.02, 0.08, slab.y - 0.02), StoneWork.tone(FRAME * Color(0.8, 0.8, 0.8), _rng, 0.14))
	BuildingParts.add_box(_body, Vector3(0, BASE - 0.6, 0), Vector3(size.x, 1.2, size.y))
	for i: int in 12:
		_sketch.box(Vector3(((i + 0.5) / 12.0 - 0.5) * room.x, BASE + WALL_HEIGHT - 0.04, 0), Vector3(room.x / 12.0 - 0.008, 0.06, room.y), BuildingParts.shade(BuildingParts.PLANK * 0.9, _rng, 0.16))
	var back: float = -room.y * 0.5
	var altar := Vector3(-0.35, BASE, back + 0.95)
	_sketch.box(altar + Vector3(0, 0.46, 0), Vector3(1.5, 0.92, 0.7), StoneWork.tone(FRAME, _rng, 0.08))
	_sketch.box(altar + Vector3(0, 0.96, 0), Vector3(1.66, 0.10, 0.82), FRAME)
	_sketch.box(altar + Vector3(0, 1.015, 0.10), Vector3(1.3, 0.012, 0.66), Color(0.66, 0.62, 0.52, 0.35))
	BuildingParts.add_box(_body, altar + Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 0.8))
	_panels(altar + Vector3(0, 1.02, -0.26))
	for side: float in [-1.0, 1.0]:
		_sketch.stick(altar + Vector3(side * 0.6, 1.02, 0.0), altar + Vector3(side * 0.6, 1.20, 0.0), 0.05, 0.03, 8, Color(0.10, 0.075, 0.035, 0.0))
		_sketch.stick(altar + Vector3(side * 0.6, 1.20, 0.0), altar + Vector3(side * 0.6, 1.36, 0.0), 0.017, 0.015, 7, Color(0.62, 0.52, 0.33, 0.0), true)
		var flame := RanftLamp.new()
		flame.position = altar + Vector3(side * 0.6, 1.37, 0.0)
		flame.is_candle = true
		flame.reach = 2.6
		flame.energy = 0.5
		add_child(flame)
	for side: float in [-1.0, 1.0]:
		_side_altar(Vector3(side * (room.x * 0.5 - 0.34), BASE, back + 2.45), side)


## Two smaller altars stand against the long walls, each with one picture.
func _side_altar(foot: Vector3, side: float) -> void:
	_sketch.box(foot + Vector3(0, 0.43, 0), Vector3(0.54, 0.86, 0.92), StoneWork.tone(FRAME, _rng, 0.08))
	_sketch.box(foot + Vector3(0, 0.90, 0), Vector3(0.62, 0.08, 1.02), FRAME)
	BuildingParts.add_box(_body, foot + Vector3(0, 0.47, 0), Vector3(0.6, 0.94, 1.0))
	var turn := Basis(Vector3.UP, -side * PI * 0.5)
	_picture(Transform3D(turn, foot + Vector3(side * 0.2, 0.94, 0)), 0.72, 3 if side < 0.0 else 4)


## Three painted boards with nameless figures: which pictures hung
## here nobody has written down.
func _panels(foot: Vector3) -> void:
	for i: int in 3:
		_picture(Transform3D(Basis.IDENTITY, foot + Vector3((i - 1) * 0.47, 0, 0)), 0.98 if i == 1 else 0.74, i)


## The boards of a picture and the paint on it, see old_painting.gdshader.
## place = middle of the lower edge, z = to the viewer.
func _picture(place: Transform3D, high: float, number: int) -> void:
	const GROUNDS: Array[Color] = [Color(0.30, 0.36, 0.42), Color(0.66, 0.50, 0.22), Color(0.36, 0.40, 0.34), Color(0.60, 0.46, 0.22), Color(0.42, 0.34, 0.26)]
	const ROBES: Array[Color] = [Color(0.62, 0.24, 0.18), Color(0.66, 0.26, 0.20), Color(0.60, 0.48, 0.30), Color(0.40, 0.44, 0.30), Color(0.58, 0.52, 0.42)]
	const CLOAKS: Array[Color] = [Color(0.34, 0.42, 0.30), Color(0.24, 0.34, 0.52), Color(0.50, 0.22, 0.20), Color(0.56, 0.24, 0.18), Color(0.28, 0.36, 0.46)]
	const WIDE: float = 0.38
	_sketch.box(place * Vector3(0, high * 0.5, 0), Vector3(WIDE + 0.07, high, 0.05), BuildingParts.OLD_LOG * 0.8, place.basis)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/old_painting.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"ground", GROUNDS[number])
	material.set_shader_parameter(&"robe", ROBES[number])
	material.set_shader_parameter(&"cloak", CLOAKS[number])
	material.set_shader_parameter(&"tall", (high - 0.08) / WIDE)
	material.set_shader_parameter(&"luck", number * 0.37)
	material.set_shader_parameter(&"leans", [0.8, 0.0, -0.8, 0.6, -0.6][number])
	var paint := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(WIDE, high - 0.08)
	paint.mesh = quad
	paint.material_override = material
	paint.transform = Transform3D(place.basis, place * Vector3(0, high * 0.5, 0.028))
	paint.visibility_range_end = 30.0
	add_child(paint)


func _steps() -> void:
	var front: float = size.y * 0.5
	for i: int in 2:
		_sketch.box(Vector3(_rng.randf_range(-0.03, 0.03), BASE - 0.19 - i * 0.17 - 0.2, front + 0.26 + i * 0.30), Vector3(1.5 + i * 0.2, 0.5, 0.56), StoneWork.tone(FRAME, _rng, 0.12))
	BuildingParts.add_box(_body, Vector3(0, -0.10, front + 0.52), Vector3(1.6, 0.2, 1.2), Basis(Vector3.RIGHT, 0.36))
	var door := SwingDoor.new()
	door.width = DOOR.x
	door.height = DOOR.y
	door.position = Vector3(DOOR.x * 0.5, BASE, front - THICK + 0.05)
	add_child(door)


## No rain and no fog in here, dim light, and a small flame at the altar.
func _air() -> void:
	var room := Vector3(size.x - THICK * 2.0, WALL_HEIGHT, size.y - THICK * 2.0)
	var zone := RoomZone.new()
	zone.name = "Room"
	zone.size = room
	zone.position = Vector3(0, BASE + room.y * 0.5, 0)
	add_child(zone)
	var probe := RoomLight.new()
	probe.room = room + Vector3(0.1, 0.1, 0.1)
	probe.share = 0.55
	probe.position = zone.position
	add_child(probe)
	var lamp := RanftLamp.new()
	lamp.position = Vector3(-room.x * 0.5 + 0.5, BASE + 1.75, -room.z * 0.5 + 0.55)
	lamp.reach = 4.6
	lamp.hangs = 1.1
	add_child(lamp)
