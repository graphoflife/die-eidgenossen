class_name RanftStoveRoom
extends Node3D
## The lower room of the cell: low, dark, warm from a stove (Bovillus saw one
## later; its form, the bench and the small window are guessed). It belongs to
## a RanftCell and carries its upper room. Local axes = those of the cell.

const FLOOR: float = 0.12
const DOOR := Vector2(-0.80, 0.80)      ## middle along the wall (+z), width
const DOOR_HIGH: float = 1.84
const WINDOW := Vector4(0.72, 1.22, 0.30, 0.24)  ## middle, height, width, height
const LOG: float = LogHouse.LOG_SIZE
const STOVE := Vector3(-0.82, 0.0, 0.86)
const STOVE_SIZE := Vector3(0.92, 1.02, 1.02)
const RAMP: float = 1.9
const EMBERS := Color(1.0, 0.46, 0.17)

var size := Vector2(3.0, 3.2)
## Underside of the floor above.
var top: float = 2.2
var wood := BuildingParts.OLD_LOG
var ember_light: float = 0.32

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 71
	add_child(_body)
	BuildingParts.build_foundation(self, _sketch, size + Vector2(0.2, 0.2), FLOOR - 0.04, _rng)
	for side: int in 4:
		_wall(side)
	_floor_and_ceiling()
	_door()
	_stove()
	_things()
	BuildingParts.add_mesh(self, _sketch)
	_air()


## Sides 0 east (door and window), 1 west, 2 south, 3 north.
func _wall(side: int) -> void:
	var out: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][side]
	var along: Vector3 = Vector3.BACK if side < 2 else Vector3.RIGHT
	var wide: float = size.y if side < 2 else size.x
	var middle: Vector3 = out * (size.x if side < 2 else size.y) * 0.5
	var lift: float = LOG * 0.4 if side < 2 else 0.0
	for i: int in ceili(top / LOG):
		var y: float = top - (i + 0.5) * LOG + lift
		if y < 0.0:
			continue
		var half: float = wide * 0.5 + 0.35 + _rng.randf_range(-0.05, 0.05)
		for piece: Vector2 in _pieces(side, y, half):
			var center: Vector3 = middle + along * (piece.x + piece.y) * 0.5
			var long: float = piece.y - piece.x
			_sketch.box(center + Vector3.UP * y, along * long + Vector3.UP * LOG * 0.94 + out.abs() * LOG, BuildingParts.shade(wood, _rng, 0.18))
			_sketch.box(center + Vector3.UP * (y - LOG * 0.5), along * minf(long, wide) + Vector3.UP * LOG * 0.2 + out.abs() * LOG * 0.7, BuildingParts.DARK)
	if side > 0:
		BuildingParts.add_box(_body, middle + Vector3.UP * top * 0.5, along * (wide + 0.24) + Vector3.UP * top + out.abs() * 0.28)
		return
	for part: Vector2 in [Vector2(-wide * 0.5 - 0.12, DOOR.x - DOOR.y * 0.5), Vector2(DOOR.x + DOOR.y * 0.5, wide * 0.5 + 0.12)]:
		BuildingParts.add_box(_body, middle + along * (part.x + part.y) * 0.5 + Vector3.UP * top * 0.5, along * (part.y - part.x) + Vector3.UP * top + out.abs() * 0.28)


## What the door and the window leave of a log of the eastern wall.
func _pieces(side: int, y: float, half: float) -> Array[Vector2]:
	if side > 0:
		return [Vector2(-half, half)]
	var door := Vector2(DOOR.x - DOOR.y * 0.5, DOOR.x + DOOR.y * 0.5)
	var found: Array[Vector2] = [Vector2(-half, half)]
	if y < FLOOR + DOOR_HIGH + LOG * 0.4:
		found = [Vector2(-half, door.x), Vector2(door.y, half)]
	if absf(y - WINDOW.y) < WINDOW.w * 0.5 + 0.02:
		var last: Vector2 = found.pop_back()
		found.append(Vector2(last.x, WINDOW.x - WINDOW.z * 0.5))
		found.append(Vector2(WINDOW.x + WINDOW.z * 0.5, last.y))
	return found


func _floor_and_ceiling() -> void:
	const BOARDS: int = 8
	for i: int in BOARDS:
		var x: float = ((i + 0.5) / BOARDS - 0.5) * size.x
		_sketch.box(Vector3(x, FLOOR - 0.03, 0), Vector3(size.x / BOARDS - 0.012, 0.06, size.y), BuildingParts.shade(BuildingParts.PLANK * 0.62, _rng, 0.2))
	for z: float in [-0.75, 0.75]:
		_sketch.box(Vector3(0, top - 0.05, z), Vector3(size.x, 0.12, 0.16), BuildingParts.shade(BuildingParts.DARK, _rng, 0.2))
	BuildingParts.add_box(_body, Vector3(0, FLOOR - 0.6, 0), Vector3(size.x + 0.25, 1.2, size.y + 0.25))


## A board door, its frame, and flat stones before it with a ramp for the feet.
func _door() -> void:
	var x: float = size.x * 0.5
	var post: Color = BuildingParts.shade(BuildingParts.PLANK * 0.8, _rng)
	for end: float in [-1.0, 1.0]:
		_sketch.box(Vector3(x, FLOOR + DOOR_HIGH * 0.5, DOOR.x + end * (DOOR.y * 0.5 + 0.03)), Vector3(0.34, DOOR_HIGH, 0.10), post)
		_sketch.box(Vector3(x, WINDOW.y + end * (WINDOW.w * 0.5 + 0.03), WINDOW.x), Vector3(0.32, 0.06, WINDOW.z + 0.14), post)
		_sketch.box(Vector3(x, WINDOW.y, WINDOW.x + end * (WINDOW.z * 0.5 + 0.03)), Vector3(0.32, WINDOW.w, 0.06), post)
	_sketch.box(Vector3(x, FLOOR + DOOR_HIGH + 0.05, DOOR.x), Vector3(0.37, 0.12, DOOR.y + 0.24), post)
	var door := SwingDoor.new()
	door.width = DOOR.y
	door.height = DOOR_HIGH
	door.position = Vector3(x - 0.05, FLOOR + 0.02, DOOR.x - DOOR.y * 0.5)
	door.rotation.y = PI * 0.5
	var hinge := Node3D.new()
	hinge.transform = door.transform
	door.transform = Transform3D.IDENTITY
	hinge.add_child(door)
	add_child(hinge)
	var from := Vector3(x, FLOOR, DOOR.x)
	# Out to where the slope is, however deep it falls here.
	var world: Vector3 = to_global(Vector3(x + RAMP, 0, DOOR.x))
	var to := Vector3(x + RAMP, TerrainShape.shared().height_at(world.x, world.z) - global_position.y - 0.05, DOOR.x)
	var stone: Color = BuildingParts.STONE
	for i: int in 4:
		_sketch.box(Vector3(x + 0.36 + i * 0.38, lerpf(FLOOR, to.y, (0.36 + i * 0.38) / RAMP) - 0.24, DOOR.x), Vector3(0.44, 0.50, 1.0 + i * 0.08), StoneWork.tone(stone, _rng, 0.14))
	var slope := Basis(Vector3.BACK, atan2(to.y - from.y, to.x - from.x))
	BuildingParts.add_box(_body, (from + to) * 0.5 - slope.y * 0.15, Vector3(from.distance_to(to), 0.30, 1.0), slope)


## Field stones smeared with clay, a flat stone on top, and a small mouth.
func _stove() -> void:
	var clay := Color(0.215, 0.165, 0.115, 1.0)
	var foot: Vector3 = STOVE + Vector3.UP * FLOOR
	var half: Vector3 = STOVE_SIZE * 0.5
	_sketch.box(foot + Vector3.UP * 0.10, Vector3(STOVE_SIZE.x + 0.10, 0.20, STOVE_SIZE.z + 0.10), StoneWork.tone(BuildingParts.STONE, _rng, 0.1))
	_sketch.hewn(foot + Vector3.UP * (0.20 + (STOVE_SIZE.y - 0.28) * 0.5), Vector3(STOVE_SIZE.x, STOVE_SIZE.y - 0.28, STOVE_SIZE.z), clay, Basis.IDENTITY, MeshSketch.ALL_FACES, _rng, 0.02, 1.0)
	_sketch.box(foot + Vector3.UP * (STOVE_SIZE.y - 0.04), Vector3(STOVE_SIZE.x + 0.08, 0.08, STOVE_SIZE.z + 0.08), StoneWork.tone(BuildingParts.STONE, _rng, 0.12))
	# Stones show where the clay has fallen off.
	for i: int in 9:
		var at := Vector3(half.x + 0.005, _rng.randf_range(0.30, 0.86), _rng.randf_range(-0.42, 0.42))
		if absf(at.z) > 0.24 or at.y > 0.68:
			_sketch.box(foot + at, Vector3(0.03, _rng.randf_range(0.08, 0.14), _rng.randf_range(0.11, 0.20)), StoneWork.tone(BuildingParts.STONE, _rng, 0.2))
	var mouth: Vector3 = foot + Vector3(half.x, 0.40, 0)
	_sketch.box(mouth, Vector3(0.05, 0.30, 0.36), StoneWork.tone(BuildingParts.STONE * 0.7, _rng, 0.1))
	_sketch.box(mouth + Vector3(0.012, 0, 0), Vector3(0.05, 0.22, 0.27), BuildingParts.DARK * 0.3)
	BuildingParts.add_box(_body, foot + Vector3.UP * STOVE_SIZE.y * 0.5, STOVE_SIZE)
	var glow := MeshInstance3D.new()
	var coals := BoxMesh.new()
	coals.size = Vector3(0.02, 0.05, 0.22)
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(0.75, 0.17, 0.03)
	red.emission_enabled = true
	red.emission = EMBERS
	red.emission_energy_multiplier = 1.6
	coals.material = red
	glow.mesh = coals
	glow.position = mouth + Vector3(0.035, -0.085, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = 30.0
	add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = EMBERS
	light.light_energy = ember_light
	light.omni_range = 2.3
	light.position = mouth + Vector3(0.22, 0.02, 0)
	light.light_specular = 0.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 9.0
	light.distance_fade_length = 3.0
	add_child(light)


## Split wood beside the stove, a bench under the window, a jug.
func _things() -> void:
	for i: int in 11:
		var row: int = floori(i / 4.0)
		var at := Vector3(-1.05 + _rng.randf_range(-0.05, 0.05), FLOOR + 0.07 + row * 0.12, -1.28 + (i % 4) * 0.15 + row * 0.05)
		_sketch.cut_log(at - Vector3(0.24, 0, 0), at + Vector3(0.24, 0, _rng.randf_range(-0.03, 0.03)), 0.062, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 6)
	var bench := Vector3(size.x * 0.5 - 0.30, FLOOR + 0.40, 0.72)
	_sketch.box(bench, Vector3(0.30, 0.055, 1.15), BuildingParts.shade(BuildingParts.PLANK, _rng))
	for z: float in [-0.42, 0.42]:
		_sketch.box(bench + Vector3(0, -0.21, z), Vector3(0.24, 0.38, 0.06), BuildingParts.shade(BuildingParts.PLANK, _rng))
	BuildingParts.add_box(_body, bench - Vector3.UP * 0.19, Vector3(0.30, 0.42, 1.15))
	_sketch.stick(bench + Vector3(0, 0.03, 0.36), bench + Vector3(0, 0.20, 0.36), 0.065, 0.045, 9, Color(0.150, 0.080, 0.045, 0.6), true)


func _air() -> void:
	var zone := RoomZone.new()
	zone.name = "Room"
	zone.size = Vector3(size.x, top - FLOOR, size.y)
	zone.position = Vector3(0, (top + FLOOR) * 0.5, 0)
	add_child(zone)
	var light := RoomLight.new()
	light.room = zone.size
	light.share = 0.17
	light.glow = Color(0.030, 0.019, 0.011)
	light.position = zone.position
	add_child(light)
