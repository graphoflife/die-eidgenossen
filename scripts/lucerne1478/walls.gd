extends Node3D
## The walls of 1478: the Musegg with its nine towers, the wall of the small
## town behind its ditch, and what was left of the older wall in the north.

const FORMS: Dictionary = {"pyramid": 0, "round": 0, "spire": 1, "clock": 2, "watch": 2, "open": 3}

@export var musegg_height: float = 9.0
@export var musegg_tower: float = 8.6
@export var town_height: float = 6.2
@export var town_tower: float = 6.4
@export var old_height: float = 4.2
@export var lake_height: float = 5.0
@export var lake_tower: float = 6.0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var plan: Dictionary = Plan1478.PLAN.data
	var musegg := PackedVector2Array()
	var towers: Array[Vector4] = []
	var gates: Array[Vector4] = []
	for tower: Array in plan.musegg:
		musegg.append(Vector2(tower[1], tower[2]))
		if tower[3] == 0:
			continue
		if tower[4] == "gate":
			gates.append(Vector4(tower[1], tower[2], 28.0, tower[3]))
		else:
			towers.append(Vector4(tower[1], tower[2], tower[3], FORMS[tower[4]]))
	var outer: Vector4 = _gate("Outer Weggistor")
	musegg.append(Vector2(outer.x, outer.y))
	gates.append(outer)
	# From the first tower down to the Reuss, from the last gate to the lake.
	musegg.insert(0, Vector2(-590, -99))
	if WorldTime.year >= Plan1478.MUSEGG_YEAR:
		_add([musegg], towers, gates, Vector2(-100, 900), musegg_height, musegg_tower, true)

	towers = []
	for tower: Array in plan.small_town_towers:
		towers.append(Vector4(tower[1], tower[2], tower[3], FORMS[tower[4]]))
	_add([Plan1478.line("small_town_wall")], towers, [_gate("Baslertor"), _gate("Bruchtor"), _gate("Obertor"), _gate("Kriensertor")] as Array[Vector4], Vector2(-250, 190), town_height, town_tower, true)

	# The older wall north of the big town, behind its dry ditch.
	var ditch: PackedVector2Array = Plan1478.points(plan.old_ditch[1])
	var old := PackedVector2Array()
	for i: int in ditch.size():
		var along: Vector2 = (ditch[mini(i + 1, ditch.size() - 1)] - ditch[maxi(i - 1, 0)]).normalized()
		old.append(ditch[i] + along.orthogonal() * -(float(plan.old_ditch[0]) + 0.1))
	_add([old], [] as Array[Vector4], [_gate("Graggentor"), _gate("Inner Weggistor"), _gate("Muehletor"), _gate("Hof gate")] as Array[Vector4], Vector2(-150, 60), old_height, town_tower, false)


	# Battlements at the water on both sides of the chapel bridge.
	var lake_walls: Array[PackedVector2Array] = []
	for course: Array in plan.lake_walls:
		lake_walls.append(Plan1478.points(course))
	towers = []
	for tower_at: Array in plan.lake_towers:
		towers.append(Vector4(tower_at[1], tower_at[2], tower_at[3], FORMS[tower_at[4]]))
	_add([lake_walls[0]], towers, [_gate("Hof bridge gate"), _gate("Water gate")] as Array[Vector4], Vector2(40, -90), lake_height, lake_tower, true)
	var landing: PackedVector2Array = Plan1478.bridge("kapellbruecke")
	_add([lake_walls[1]], [] as Array[Vector4], [] as Array[Vector4], Vector2(-120, 230), lake_height, lake_tower, true, landing[-1])


## x, z, direction of the road in degrees, height.
func _gate(called: String) -> Vector4:
	for gate: Array in Plan1478.PLAN.data.gates:
		if gate[0] == called:
			var way: Array = gate[4]
			var out := Vector2(way[1][0] - way[0][0], way[1][1] - way[0][1])
			return Vector4(gate[1], gate[2], rad_to_deg(atan2(out.x, out.y)), gate[3])
	return Vector4.ZERO


func _add(lines: Array[PackedVector2Array], towers: Array[Vector4], gates: Array[Vector4], inner: Vector2, high: float, tower: float, walk: bool, opening := Vector2.INF) -> void:
	var walls := preload("res://scripts/lucerne/town_walls.gd").new()
	walls.lines = lines
	walls.towers = towers
	walls.gates = gates
	walls.inner = inner
	walls.wall_height = high
	walls.tower_size = tower
	walls.with_walk = walk
	if opening != Vector2.INF:
		walls.openings = [opening]
	add_child(walls)
