extends "res://scripts/lucerne/townsfolk.gd"
## People of 1950 on the promenade, the pavements, the squares and the bridge.


var _modern_kind := People1950.Kind.GENTLEMAN


func _init() -> void:
	count = 64
	pace = 1.05
	talking_groups = 6
	reach = 140.0
	streets = []
	walked = []
	for lane: Array in [[2.2, 1.6, 30.0, QuayPlan.along_at(QuayPlan.LAST_X) - 8.0], [1.3, 6.6, 30.0, QuayPlan.along_at(QuayPlan.LAST_X) - 8.0], [1.8, 25.4, 36.0, 600.0]]:
		var from: float = lane[2]
		while from < float(lane[3]) - 60.0:
			var to: float = minf(from + 260.0, lane[3])
			var line: Array[Vector2] = []
			var along: float = from
			while along <= to:
				line.append(QuayPlan.spot(along, lane[1]))
				along += 12.0
			streets.append([lane[0] * 0.5, line])
			from += 200.0
	var bridge: PackedVector2Array = QuayPlan.seebruecke()
	var aside: Vector2 = (bridge[1] - bridge[0]).normalized().orthogonal() * (QuayPlan.BRIDGE_WIDE - QuayPlan.BRIDGE_PAVEMENT) * 0.5
	for side: float in [-1.0, 1.0]:
		streets.append([1.2, [bridge[0] + aside * side, bridge[1] + aside * side]])
	streets.append([1.6, [Vector2(-500, 125), Vector2(-478, 113), Vector2(-440, 82), Vector2(-412, 74), Vector2(-388, 69)]])
	streets.append([1.2, [Vector2(-428, 31.5), Vector2(-396, 36.0), Vector2(-383, 31)]])
	streets.append([1.6, [Vector2(-345, 292), Vector2(-235, 292)]])
	for i: int in streets.size():
		walked.append(i)
	talked_in = [0, 5, 2, 7]
	meeting_points = [Vector2(-414, 53), Vector2(-430, 72), Vector2(-296, 258), QuayPlan.spot(236, 11.0), QuayPlan.spot(170, 3.0)]


func _dress(_kind: TownPeople.Kind) -> FigureLook:
	_modern_kind = People1950.any_kind(_rng)
	return People1950.dress(_modern_kind, _rng)


func _trade(_town_kind: TownPeople.Kind) -> StringName:
	return StringName((People1950.Kind.find_key(_modern_kind) as String).to_lower())


func _floor(at: Vector2) -> Vector3:
	return Vector3(at.x, QuayPlan.paving(at), at.y)
