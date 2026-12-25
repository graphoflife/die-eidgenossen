class_name RestCorner
extends Node3D
## Station of the test world: a fire by the pond with company, a log, a stone
## and a bench to sit on, and a cold fireplace to light.

const MIDDLE := Vector2(62.0, -22.6)
const COLD := Vector2(74.0, -22.0)

var fire := CampFire.new()
var cold_fire := CampFire.new()
var companion := Companion.new()
var sign_board: Station
var seats: Array[RestSeat] = []

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _sketch := MeshSketch.new()


func _ready() -> void:
	_rng.seed = 5
	add_child(_body)
	fire.position = _shape.on_ground(MIDDLE)
	fire.burning_at_start = true
	fire.wood_at = Vector3(-1.75, 0, 0.25)
	add_child(fire)
	cold_fire.position = _shape.on_ground(COLD)
	add_child(cold_fire)
	# Around the fire: a log with the water behind the flames, a stone, a stump.
	_log(MIDDLE + Vector2(0.0, -1.75), Vector3(0, 0, 1), 2.1, 0.38, fire)
	_stone(MIDDLE + Vector2(1.95, 0.1), Vector3(-1, 0, 0), fire)
	_log(COLD + Vector2(0.1, -1.7), Vector3(0, 0, 1), 1.9, 0.36, cold_fire)
	_bench(Vector2(50.5, -20.6), Vector3(0.18, 0, 1).normalized())
	var stump: Vector3 = _shape.on_ground(MIDDLE + Vector2(-1.55, -1.0))
	_sketch.cut_log(stump + Vector3(0, -0.1, 0), stump + Vector3(0, 0.41, 0), 0.24, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 11)
	BuildingParts.add_box(_body, stump + Vector3(0, 0.2, 0), Vector3(0.42, 0.40, 0.42))
	var to_fire := Vector3(MIDDLE.x - stump.x, 0, MIDDLE.y - stump.z).normalized()
	companion.position = stump + to_fire * (SeatFinder.BACK + 0.04)
	companion.position.y = _shape.height_at(companion.position.x, companion.position.z)
	companion.rotation.y = atan2(-to_fire.x, -to_fire.z)
	companion.seat_height = stump.y + 0.41 - companion.position.y
	companion.fire = fire
	add_child(companion)
	BuildingParts.add_mesh(self, _sketch)
	sign_board = Station.new(_shape.on_ground(MIDDLE + Vector2(-5.6, 3.0)), 160.0, "Fire and rest", "Hear how")
	sign_board.used.connect(func() -> void: Lesson.remark("learn_rest", 9.0))
	add_child(sign_board)


## A fireplace to light again and wood for both.
func make_ready() -> void:
	cold_fire.clear_away()
	if fire.wood < 3 or not fire.burns():
		fire.clear_away()
		fire.fuel = 2.6
		fire.catch_fire()


func _log(at: Vector2, view: Vector3, long: float, high: float, by: CampFire) -> void:
	var foot: Vector3 = _shape.on_ground(at)
	var along: Vector3 = view.cross(Vector3.UP) * long * 0.5
	var r: float = high * 0.55
	_sketch.cut_log(foot - along + Vector3.UP * (high - r), foot + along + Vector3.UP * (high - r + 0.01), r, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 12)
	BuildingParts.add_box(_body, foot + Vector3.UP * high * 0.5, Vector3(long, high, r * 1.7), Basis(Vector3.UP, atan2(view.x, view.z)))
	_seat(foot, view, long, high, by)


func _stone(at: Vector2, view: Vector3, by: CampFire) -> void:
	var foot: Vector3 = _shape.on_ground(at)
	StoneWork.boulder(_sketch, Transform3D(Basis(Vector3.UP, 0.5), foot + Vector3(0, 0.05, 0)), Vector3(0.98, 0.72, 0.84), _rng, StoneWork.tone(BuildingParts.STONE, _rng, 0.1))
	BuildingParts.add_box(_body, foot + Vector3.UP * 0.2, Vector3(0.55, 0.42, 0.62))
	_seat(foot, view, 0.6, 0.42, by)


## Split trunk on two stones, like the ones beside the real ways.
func _bench(at: Vector2, view: Vector3) -> void:
	var foot: Vector3 = _shape.on_ground(at)
	var turn := Basis(Vector3.UP, atan2(view.x, view.z))
	for side: float in [-0.62, 0.62]:
		StoneWork.boulder(_sketch, Transform3D(turn, foot + turn * Vector3(side, 0.12, 0)), Vector3(0.42, 0.56, 0.46), _rng, StoneWork.tone(BuildingParts.STONE, _rng, 0.15))
	_sketch.hewn(foot + Vector3(0, 0.44, 0), Vector3(1.9, 0.09, 0.38), BuildingParts.OLD_LOG, turn, MeshSketch.ALL_FACES, _rng, 0.014, 0.4)
	BuildingParts.add_box(_body, foot + Vector3.UP * 0.25, Vector3(1.9, 0.5, 0.42), turn)
	_seat(foot, view, 1.9, 0.485, null)


func _seat(foot: Vector3, view: Vector3, width: float, height: float, by: CampFire) -> void:
	var seat := RestSeat.new(foot, view, width, height, by)
	seats.append(seat)
	add_child(seat)
