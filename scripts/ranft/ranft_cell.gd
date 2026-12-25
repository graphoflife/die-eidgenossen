class_name RanftCell
extends RoomHouse
## The cell of Niklaus von Fluee, built against the back wall of the chapel:
## fir logs, two storeys, stairs to the upper room, two small windows, no table
## and no bed (Bonstetten, 31 December 1478; Woelflin, 1501). The measures are
## guessed. Local axes = world axes; the chapel stands to the west.

const DOOR_AT: float = -0.85
const STAIR_WIDE: float = 0.95
const LANDING: float = 1.24
## Between wall and stairs, so that they pass the corner of the chapel.
const OUTSIDE: float = 0.34

## Height of the upper floor above the ground here; the chapel's floor.
var floor_height: float = 2.4

var below: RanftStoveRoom
var _stairs_foot: Vector3


func _init() -> void:
	super()
	size = RanftPlan.HERMITAGE.size
	wall_height = 2.25
	room_height = 1.95
	roof_rise = 0.95
	eaves = 0.34
	gable_overhang = 0.55
	sag = 0.05
	wood = BuildingParts.OLD_LOG * Color(0.72, 0.68, 0.64)
	dressed = false
	woodpile = false
	has_things = false
	build_seed = 67
	daylight_share = 0.34
	window_light = 6.0
	window_reach = 4.5


func _ready() -> void:
	base_height = floor_height
	floor_thick = 0.12
	var squint: Vector4 = RanftChapel.SQUINT
	openings = [
		{side = Wall.FRONT, at = DOOR_AT, width = 0.82, bottom = 0.0, height = 1.84, kind = "door"},
		# To the altar. The chapel lies turned, so its +x is our +z.
		{side = Wall.LEFT, at = RanftPlan.CHAPEL.at.y + squint.x - RanftPlan.HERMITAGE.at.y, width = squint.z, bottom = squint.y, height = squint.w, kind = "squint"},
		# To the people and the gorge.
		{side = Wall.RIGHT, at = 0.25, width = 0.50, bottom = 0.95, height = 0.46, kind = "window"},
	]
	super()
	var glow := WindowGlow.new()
	glow.size = Vector2(0.50, 0.46)
	glow.lit_from = 17.6
	glow.lit_until = 7.2
	glow.energy = 1.4
	glow.position = Vector3(size.x * 0.5 - 0.02, floor_height + 1.18, 0.25)
	glow.rotation.y = PI * 0.5
	add_child(glow)


## The lower storey is a room of its own, entered from below.
func _build_base() -> void:
	below = RanftStoveRoom.new()
	below.name = "StoveRoom"
	below.size = size
	below.top = floor_height - 0.03
	below.wood = wood
	add_child(below)


## A landing before the door on tall posts, and a few steps up the slope beside
## the chapel, to the west. For the feet there is a smooth ramp.
func _build_steps(_side: Wall, _opening: Dictionary) -> void:
	var middle: float = size.y * 0.5 + OUTSIDE + STAIR_WIDE * 0.5
	var right: float = DOOR_AT + 0.62
	var left: float = right - LANDING
	var foot_x: float = left - 0.3
	while floor_height - _ground(foot_x, middle) > (left - foot_x) * tan(deg_to_rad(36.0)) and foot_x > left - 7.0:
		foot_x -= 0.1
	_stairs_foot = Vector3(foot_x, _ground(foot_x, middle), middle)
	var drop: float = floor_height - _stairs_foot.y
	var boards: Color = BuildingParts.PLANK * Color(0.75, 0.75, 0.75)
	for i: int in 6:
		_sketch.box(Vector3(left + (i + 0.5) * LANDING / 6.0, floor_height - 0.03, middle), Vector3(LANDING / 6.0 - 0.012, 0.06, STAIR_WIDE), BuildingParts.shade(boards, _rng, 0.2))
	BuildingParts.add_box(_body, Vector3((left + right) * 0.5, floor_height - 0.12, middle - 0.1), Vector3(right - left, 0.24, STAIR_WIDE + 0.2))
	var steps: int = maxi(ceili(drop / 0.21), 2)
	for i: int in range(1, steps):
		var share: float = float(i) / steps
		_sketch.box(Vector3(lerpf(left, foot_x, share - 0.5 / steps), floor_height - drop * share - 0.025, middle), Vector3(0.32, 0.05, STAIR_WIDE - 0.06), BuildingParts.shade(boards, _rng, 0.22))
	var top := Vector3(left, floor_height, middle)
	var slope := Basis(Vector3.BACK, atan2(top.y - _stairs_foot.y, top.x - _stairs_foot.x))
	var long: float = top.distance_to(_stairs_foot)
	BuildingParts.add_box(_body, (top + _stairs_foot) * 0.5 - slope.y * 0.12, Vector3(long + 0.25, 0.24, STAIR_WIDE), slope)
	for side: float in [-1.0, 1.0]:
		_sketch.box((top + _stairs_foot) * 0.5 + Vector3(0, -0.12, side * STAIR_WIDE * 0.48), Vector3(long, 0.20, 0.07), BuildingParts.shade(boards, _rng), slope)
	# Posts carry the landing; a plain pole keeps one from falling into the gorge.
	var out := Vector3(0, 0, STAIR_WIDE * 0.5 + 0.03)
	var corner := Vector3(right, floor_height, middle)
	for post: Vector3 in [corner + out, top + out, corner - out]:
		var high: float = 0.92 if post.z > middle else -0.05
		_sketch.stick(Vector3(post.x, _ground(post.x, post.z) - 0.4, post.z), post + Vector3.UP * high, 0.075, 0.060, 6, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
	_sketch.stick(corner + out + Vector3.UP * 0.86, top + out + Vector3.UP * 0.86, 0.045, 0.045, 6, BuildingParts.OLD_LOG)
	_sketch.stick(corner + out + Vector3.UP * 0.86, corner + Vector3(0, 0.86, -STAIR_WIDE * 0.5), 0.045, 0.045, 6, BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, (corner + top) * 0.5 + out + Vector3.UP * 0.45, Vector3(right - left, 0.95, 0.08))
	BuildingParts.add_box(_body, corner + Vector3(0.04, 0.45, 0), Vector3(0.08, 0.95, STAIR_WIDE))


## The ground under a spot of the house, in the house's own height.
func _ground(x: float, z: float) -> float:
	return TerrainShape.shared().height_at(global_position.x + x, global_position.z + z) - global_position.y


## Where the stairs begin on the ground, and the boards before the door. In the world.
func stairs_foot() -> Vector3:
	return to_global(_stairs_foot)


## Before the lower door, and just inside of it. In the world.
func lower_door() -> PackedVector3Array:
	var middle: float = RanftStoveRoom.DOOR.x
	return [to_global(Vector3(size.x * 0.5 + 2.4, _ground(size.x * 0.5 + 2.4, middle) + 0.1, middle)), to_global(Vector3(0.45, RanftStoveRoom.FLOOR, middle))]


func landing() -> Vector3:
	return to_global(Vector3(DOOR_AT, floor_height, size.y * 0.5 + OUTSIDE + STAIR_WIDE * 0.5))


## A bare floor: a worn block of wood for the head and a thin blanket. The
## stove is in the lower room.
func _furnish(room: Vector3) -> void:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ground: float = base_height + 0.035
	var back: float = -room.z * 0.5
	sketch.cut_log(Vector3(-0.95, ground + 0.09, back + 0.28), Vector3(-0.95, ground + 0.09, back + 0.70), 0.095, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	var blanket := Color(0.125, 0.105, 0.080, 0.35)
	for i: int in 3:
		sketch.box(Vector3(0.42, ground + 0.02 + i * 0.03, back + 0.46), Vector3(0.62 - i * 0.03, 0.03, 0.44 - i * 0.02), BuildingParts.shade(blanket, rng, 0.1), Basis(Vector3.UP, 0.08 + i * 0.03))
	# A low ledge along the wall to sit on. Guessed.
	sketch.box(Vector3(room.x * 0.5 - 0.16, ground + 0.36, 0.35), Vector3(0.30, 0.05, 1.5), BuildingParts.shade(BuildingParts.PLANK, rng))
	for z: float in [-0.25, 0.95]:
		sketch.box(Vector3(room.x * 0.5 - 0.16, ground + 0.17, z), Vector3(0.24, 0.34, 0.06), BuildingParts.shade(BuildingParts.PLANK, rng))
	# A wooden cross on the wall beside the window to the altar.
	var cross := Vector3(-room.x * 0.5 + 0.03, ground + 1.35, -0.45)
	sketch.box(cross, Vector3(0.03, 0.34, 0.035), BuildingParts.DARK)
	sketch.box(cross + Vector3(0, 0.07, 0), Vector3(0.03, 0.035, 0.20), BuildingParts.DARK)
	BuildingParts.add_mesh(self, sketch)
	var lamp := RanftLamp.new()
	lamp.position = Vector3(room.x * 0.5 - 0.22, ground + 0.45, -0.25)
	lamp.energy = 1.1
	add_child(lamp)
