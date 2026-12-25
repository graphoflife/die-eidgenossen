class_name CheckLines
extends RefCounted
## Follows quays, banks and streets and looks for gaps, steps and offsets.

const BRIDGE_SIDE: float = 5.0
## An edge that comes back within this length is a pillar or a post, made on purpose.
const PILLAR: float = 1.6
## Stairs and piers stand out to the water and come back within this length.
const STAIRS: float = 6.5

var _check: Node
var _shape: TerrainShape


func _init(check: Node) -> void:
	_check = check
	_shape = check.shape()


func run() -> void:
	for bank: String in ["right_bank", "left_bank"]:
		_quay(bank, Plan1478.line(bank))
	var brook: Array = Plan1478.PLAN.data.brook
	for side: float in [-1.0, 1.0]:
		_quay("brook", KitLine.beside(Plan1478.points(brook[1]), side * (float(brook[0]) + 0.25)), true)
	for street: Array in Plan1478.streets():
		_street(street[0], GradedWay.round_off(street[2]))


func _quay(called: String, line: PackedVector2Array, low: bool = false) -> void:
	var tops := PackedFloat32Array()
	var faces := PackedFloat32Array()
	var spots := PackedVector3Array()
	var seen: int = 0
	var run := PackedVector2Array(GradedWay.even_steps(line, _check.sample))
	for i: int in run.size():
		var at: Vector2 = run[i]
		var good: bool = _shape.town_distance(at.x, at.y) < 4.5 and not _near_bridge(at) and maxf(absf(at.x), absf(at.y)) < 590.0
		if low and good:
			good = _shape.lake_distance(at.x, at.y) > 3.0
		if not good:
			_judge(called, spots, tops, faces)
			tops.clear()
			faces.clear()
			spots.clear()
			continue
		seen += 1
		var along: Vector2 = (run[mini(i + 4, run.size() - 1)] - run[maxi(i - 4, 0)]).normalized()
		var land: Vector2 = along.orthogonal()
		if _wet(at + land * 1.6) < _wet(at - land * 1.6):
			land = -land
		var water: float = _shape.water_level_at(at.x - land.x * 1.2, at.y - land.y * 1.2)
		var in3 := Vector3(land.x, 0, land.y)
		var foot := Vector3(at.x, water, at.y)
		var face: Dictionary = _check.ray(foot - in3 * 1.8 + Vector3.UP * 0.45, foot + in3 * 2.2 + Vector3.UP * 0.45, true)
		var top: Dictionary = _check.ray(foot + in3 * 0.4 + Vector3.UP * 4.4, foot + in3 * 0.4 - Vector3.UP * 0.6, true)
		var held: Dictionary = _check.ray(foot + in3 * 0.4 + Vector3.UP * 4.4, foot + in3 * 0.4 - Vector3.UP * 0.6, false)
		if face.is_empty() or top.is_empty():
			_check.found().add("gap in the wall", called, foot)
			_judge(called, spots, tops, faces)
			tops.clear()
			faces.clear()
			spots.clear()
			continue
		# A town wall or a tower stands on the quay.
		if VisibleCopy.owner_of(top.collider) != "quays":
			continue
		if held.is_empty() or absf(held.position.y - top.position.y) > 0.12:
			_check.found().add("one does not stand on the wall", called, top.position, 9.0 if held.is_empty() else absf(held.position.y - top.position.y))
		tops.append(top.position.y)
		# Boats and piles in front of the wall do not belong to it.
		var is_wall: bool = VisibleCopy.owner_of(face.collider) == "quays"
		faces.append(((face.position as Vector3) - foot).dot(in3) if is_wall else (faces[-1] if not faces.is_empty() else 0.0))
		spots.append(top.position)
	_judge(called, spots, tops, faces)
	print("%s: %.0f m of wall looked at" % [called, seen * _check.sample])


func _judge(called: String, spots: PackedVector3Array, tops: PackedFloat32Array, faces: PackedFloat32Array) -> void:
	_jumps("step in the top", called, spots, tops, _check.step_seen)
	_jumps("offset in the face", called, spots, faces, _check.offset_seen)


func _jumps(kind: String, called: String, spots: PackedVector3Array, values: PackedFloat32Array, limit: float) -> void:
	var back: int = int((STAIRS if limit == _check.offset_seen else PILLAR) / _check.sample)
	var i: int = 1
	while i < values.size():
		var jump: float = values[i] - values[i - 1]
		if absf(jump) > limit:
			var returns: int = 0
			for k: int in range(i + 1, mini(i + back, values.size())):
				if absf(values[k] - values[i - 1]) < limit:
					returns = k
					break
			if returns > 0:
				i = returns + 1
				continue
			_check.found().add(kind, called, spots[i], absf(jump))
		i += 1


## Steps in the middle of a street, for the eye and for the foot.
func _street(_called: String, line: PackedVector2Array) -> void:
	for seen: bool in [false]:
		var last: float = INF
		for at: Vector2 in GradedWay.even_steps(line, _check.sample):
			if _near_bridge(at) or _check.is_wet(at):
				last = INF
				continue
			var foot: Vector3 = _shape.on_ground(at)
			var hit: Dictionary = _check.ray(foot + Vector3.UP * 1.6, foot - Vector3.UP * 1.0, seen)
			if hit.is_empty():
				last = INF
				continue
			if last != INF and absf(hit.position.y - last) > 0.22:
				_check.found().add("step in a street", VisibleCopy.owner_of(hit.collider), hit.position, absf(hit.position.y - last))
			last = hit.position.y


func _near_bridge(at: Vector2) -> bool:
	for called: String in Plan1478.PLAN.data.bridges:
		var bridge: PackedVector2Array = Plan1478.bridge(called)
		for i: int in bridge.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, bridge[i], bridge[i + 1])) < BRIDGE_SIDE:
				return true
	return false


## Metres to the water, negative in it.
func _wet(at: Vector2) -> float:
	return minf(_shape.lake_distance(at.x, at.y), _shape.shores.river_at(at.x, at.y).x)
