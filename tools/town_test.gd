extends Node
## A robot walks the ways of the valley town and up to every door. Open town_test.tscn,
## press F6; also with --headless.

const NEAR_TOWN: float = 150.0        ## metres from the well
const PATIENCE: int = 30              ## strides without getting on
const DOOR_REACHED: float = 0.5       ## metres from the door
const BUILDINGS: int = 15
const SAME: float = 0.35              ## metres the land may differ from the written floor

var _robot := CheckRobot.new()
var _shape: TerrainShape
var _failures: int = 0


func _ready() -> void:
	add_child((load("res://scenes/valley.tscn") as PackedScene).instantiate())
	_shape = TerrainShape.shared()
	add_child(_robot)
	for i: int in 10:
		await get_tree().physics_frame
	var places := TownPlaces.new("res://data/valley/town_places.json")
	_check("all buildings have a place", places.buildings.size() == BUILDINGS, "%d of %d" % [places.buildings.size(), BUILDINGS])
	for building: Dictionary in places.buildings:
		_door(building)
		if building.kind == "chapel":
			await _chapel(building)
		elif building.has("room"):
			_enter(building)
		elif building.has("forge"):
			_forge(building)
	for way: GradedWay in _shape.ways:
		_way(way)
	print("town test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _door(building: Dictionary) -> void:
	var path: Array = building.path.duplicate()
	path.reverse()
	var stands: bool = _robot.put(_shape.on_ground(Vector2(path[0][0], path[0][1])))
	var left: float = INF
	for i: int in range(1, path.size() if stands else 1):
		left = _go(Vector2(path[i][0], path[i][1]), DOOR_REACHED)
	var floor_off: float = absf(_robot.global_position.y - float(building.floor))
	_check("one can walk to the door of %s" % building.name, stands and left <= DOOR_REACHED and floor_off < SAME,
		"%.1f m left, %.2f m from the floor, held by %s" % [left, floor_off, _holder()])


## Through the door into the room and out again.
func _enter(building: Dictionary) -> void:
	var goal: Array = building.room.inside
	var left: float = _go(Vector2(goal[0], goal[2]), DOOR_REACHED)
	var floor_off: float = absf(_robot.global_position.y - float(goal[1]))
	_check("one can walk into %s" % building.name, left <= DOOR_REACHED and floor_off < 0.1, "%.1f m left, %.2f m from the floor, held by %s" % [left, floor_off, _holder()])
	left = _go(Vector2(building.door[0], building.door[2]), DOOR_REACHED)
	_check("and out of it again", left <= DOOR_REACHED, "%.1f m left" % left)


func _forge(building: Dictionary) -> void:
	for id: String in ["gate", "inside", "gate"]:
		var goal: Array = building.forge[id]
		var left: float = _go(Vector2(goal[0], goal[2]), DOOR_REACHED)
		var floor_off: float = absf(_robot.global_position.y - float(building.floor))
		_check("at the forge of %s one can walk to: %s" % [building.name, id], left <= DOOR_REACHED and floor_off < 0.1, "%.1f m left, %.2f m from the floor, held by %s" % [left, floor_off, _holder()])


## With all its furniture: up the aisle to the altar, to the bell rope, and out.
func _chapel(building: Dictionary) -> void:
	var within := find_children("Within", "NearPart", true, false)[0] as NearPart
	within.comes_at = 1.0e6
	within.goes_at = 2.0e6
	var waited: int = 0
	while within.part == null and waited < 600:
		waited += 1
		await get_tree().physics_frame
	await get_tree().physics_frame
	_check("the inside of the chapel is built", within.part is KitNave, "after %d frames" % waited)
	# The robot is no player, so nobody opens the door for it; the leaf has no body.
	_enter_until(building, ["inside", "before_altar", "inside", "rope"])
	var rope := within.find_children("*", "BellRope", true, false)[0] as BellRope
	rope.ring()
	_check("the bell rings", rope._voice.stream != null and rope._since == 0.0, "")


func _enter_until(building: Dictionary, stops: Array) -> void:
	for id: String in stops:
		var goal: Array = building.room[id]
		var left: float = _go(Vector2(goal[0], goal[2]), DOOR_REACHED)
		_check("in %s one can walk to: %s" % [building.name, id], left <= DOOR_REACHED, "%.1f m left, held by %s" % [left, _holder()])
	_enter(building)


func _way(way: GradedWay) -> void:
	var id: String = "way to %s" % way.line[-1].round()
	var course: PackedVector2Array = GradedWay.even_steps(way.line, 1.0)
	var stuck: int = 0
	var long: int = 0
	var stands: bool = false
	for at: Vector2 in course:
		if at.length() > NEAR_TOWN or at.length() < 2.0:
			stands = false
			continue
		if not stands:
			stands = _robot.put(_shape.on_ground(at))
			continue
		long += 1
		if _go(at, 0.6) > 0.6:
			stuck += 1
			print("  stuck on %s at %s, held by %s" % [id, _robot.flat(), _holder()])
			stands = false
	_check("%s is free" % id, stuck == 0 and (long > 10 or long == 0), "%d m, stuck %d times" % [long, stuck])


## Walks there; metres left at the end.
func _go(goal: Vector2, near: float) -> float:
	var best: float = INF
	var waits: int = 0
	_robot.held_by = null
	while waits < PATIENCE:
		var left: Vector2 = goal - _robot.flat()
		if left.length() <= near:
			return left.length()
		if left.length() < best - 0.02:
			best = left.length()
			waits = 0
		else:
			waits += 1
		_robot.stride(left.normalized())
	return goal.distance_to(_robot.flat())


func _holder() -> String:
	var node: Node = _robot.held_by as Node
	return "nothing" if node == null else String(node.get_path()).get_slice("/World/", 1)


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok    " if good else "FAILED", what, detail])
	if not good:
		_failures += 1
